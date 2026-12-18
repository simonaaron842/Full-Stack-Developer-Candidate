# GitHub Push Event Ingestion Service

A production-grade Ruby on Rails API service that ingests GitHub Push events from the public API, enriches them with contributor and repository metadata, and stores everything in PostgreSQL for analysis.

## Architecture Overview

```
Sidekiq Scheduler → GitHub Public API → PostgreSQL
       ↓                                     ↑
  Enrichment Workers ──────────────────────────
       ↓
  MinIO (S3-compatible object storage)
```

**Stack:** Ruby 3.2.2 · Rails 7.1 (API-only) · PostgreSQL 16 · Redis 7 · Sidekiq 7 · MinIO · Docker Compose

---

## Quick Start
//Getting ready for it

### Prerequisites

- Docker Desktop for macOS (running)

### 1. Start the System

```bash
docker compose up --build
```

This brings up all services:
- **web** — Rails API on `http://localhost:3000`
- **sidekiq** — Background job processor with scheduled ingestion
- **postgres** — PostgreSQL 16
- **redis** — Redis 7
- **minio** — S3-compatible object storage (console at `http://localhost:9001`)

The database is automatically created and migrated on first boot.

### 2. Run Ingestion (Manual)

```bash
docker compose run --rm ingest
```

This executes a single ingestion cycle against the GitHub Public Events API, fetches PushEvents, and persists them with structured data.

### 3. Run Tests

```bash
docker compose run --rm test
```

Runs the full RSpec suite with model, service, job, and request specs.

---

## How It Works

### Ingestion Pipeline

1. **Scheduled polling** — Sidekiq cron triggers `IngestEventsJob` every 2 minutes
2. **Fetch events** — `GithubClient` calls `https://api.github.com/events` with conditional requests (ETag/304)
3. **Filter** — Only `PushEvent` types are processed
4. **Persist** — Each event is stored with structured columns (`ref`, `head`, `before`, `push_id`) and the raw JSON payload
5. **Deduplicate** — Unique constraint on `github_event_id` prevents duplicates
6. **Enqueue enrichment** — Asynchronous Sidekiq jobs fetch full actor/repository profiles

### Enrichment

Actors and repositories are enriched asynchronously:
- Full user profiles (name, company, public repos, followers)
- Repository metadata (language, stars, forks, description)
- Contributor avatars stored in MinIO
- 24-hour TTL prevents redundant API calls

### Rate Limit Management

The system is designed for unauthenticated API access (60 requests/hour):
- Conditional requests with ETag reduce consumed quota
- Server-directed `X-Poll-Interval` is respected
- Rate limit state persists across restarts in PostgreSQL
- Safety threshold blocks requests when fewer than 5 remaining
- Rate-limited ingestion logs the event and waits for reset

---

## API Endpoints

| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/api/v1/health` | System health check (database, Redis, MinIO) |
| `GET` | `/api/v1/stats` | Ingestion statistics, event counts, rate limit status |
| `GET` | `/api/v1/push_events` | Paginated push events (filterable by actor, repo, date) |
| `GET` | `/api/v1/push_events/:id` | Single event with raw payload |
| `GET` | `/api/v1/actors` | Paginated actors (searchable by login) |
| `GET` | `/api/v1/actors/:id` | Actor detail with recent push events |
| `GET` | `/api/v1/repositories` | Paginated repositories (filterable by language) |
| `GET` | `/api/v1/repositories/:id` | Repository detail with recent push events |
| `GET` | `/sidekiq` | Sidekiq Web UI for job monitoring |

### Query Parameters

**Push Events:**
- `repository_id` — Filter by repository
- `actor_id` — Filter by actor
- `enriched=true` — Only enriched events
- `since=2024-01-01T00:00:00Z` — Events after date
- `page`, `per_page` — Pagination

**Repositories:**
- `language=Ruby` — Filter by programming language
- `search=keyword` — Search by name

**Actors:**
- `search=username` — Search by login

---

## How to Verify It's Working

### Step 1: Check System Health

```bash
curl http://localhost:3000/api/v1/health | python3 -m json.tool
```

Expected output:
```json
{
  "status": "healthy",
  "checks": {
    "database": true,
    "redis": true,
    "object_storage": true
  }
}
```

### Step 2: Run Manual Ingestion

```bash
docker compose run --rm ingest
```

Expected log output:
```
[2024-01-01 00:00:00] INFO -- Starting GitHub PushEvent ingestion...
[2024-01-01 00:00:01] INFO -- Page 1: found 12 PushEvents out of 30 total events
[2024-01-01 00:00:02] INFO -- Page 2: found 8 PushEvents out of 30 total events
[2024-01-01 00:00:02] INFO -- Ingestion complete: 20 persisted, 0 skipped, 0 failed (1.85s)
[2024-01-01 00:00:02] INFO -- Ingestion summary:
[2024-01-01 00:00:02] INFO --   Events fetched:   20
[2024-01-01 00:00:02] INFO --   Events persisted: 20
[2024-01-01 00:00:02] INFO --   Events skipped:   0
[2024-01-01 00:00:02] INFO --   Events failed:    0
[2024-01-01 00:00:02] INFO --   API requests:     3
[2024-01-01 00:00:02] INFO -- Done.
```

### Step 3: Query Ingested Data

```bash
curl http://localhost:3000/api/v1/stats | python3 -m json.tool
```

```bash
curl http://localhost:3000/api/v1/push_events | python3 -m json.tool
```

### Step 4: Check Database Directly

```bash
docker compose exec postgres psql -U github_ingest -d github_ingest_development -c "
  SELECT COUNT(*) as total_events FROM push_events;
  SELECT COUNT(*) as total_actors FROM actors;
  SELECT COUNT(*) as total_repositories FROM repositories;
"
```

### Step 5: Monitor Continuous Ingestion

```bash
docker compose logs -f sidekiq
```

You should see ingestion runs every 2 minutes and enrichment jobs processing in between.

### Step 6: Check Sidekiq Dashboard

Open `http://localhost:3000/sidekiq` in your browser to see:
- Job queues and their sizes
- Scheduled jobs
- Retry queue
- Failed jobs

### Step 7: Verify Object Storage

Open `http://localhost:9001` in your browser (login: `minioadmin` / `minioadmin`) to see:
- `github-ingest-avatars` bucket with stored avatar images
- `github-ingest-raw-events` bucket with archived event payloads

---

## Database Schema

### Tables

| Table | Purpose | Key Columns |
|-------|---------|-------------|
| `push_events` | Core event data | `github_event_id`, `push_id`, `ref`, `head`, `before`, `raw_payload` |
| `actors` | GitHub users/contributors | `github_id`, `login`, `avatar_url`, `raw_payload` |
| `repositories` | GitHub repositories | `github_id`, `name`, `language`, `stargazers_count` |
| `ingestion_logs` | Audit trail per run | `status`, `events_fetched`, `events_persisted`, `duration_seconds` |
| `rate_limit_states` | GitHub API rate tracking | `remaining`, `resets_at`, `last_etag`, `server_poll_interval` |

All queryable fields are indexed. Raw payloads are stored as JSONB for flexibility.

---

## Project Structure

```
├── app/
│   ├── controllers/api/v1/    # Versioned REST endpoints
│   ├── jobs/                  # Sidekiq background workers
│   ├── models/                # ActiveRecord models with validations
│   └── services/              # Core business logic
│       ├── github_client.rb           # HTTP client with rate limiting
│       ├── event_ingestion_service.rb # Main ingestion pipeline
│       ├── actor_enrichment_service.rb
│       ├── repository_enrichment_service.rb
│       └── object_storage_service.rb  # MinIO/S3 integration
├── config/
│   ├── sidekiq.yml            # Queue configuration and schedules
│   └── initializers/          # Lograge, Sidekiq, S3 setup
├── db/migrate/                # Schema migrations
├── lib/tasks/github.rake      # CLI ingestion commands
├── spec/                      # RSpec test suite
│   ├── models/
│   ├── services/
│   ├── jobs/
│   └── requests/
├── docker-compose.yml
├── Dockerfile
└── DESIGN_BRIEF.md
```

---

## Useful Commands

```bash
# View live logs
docker compose logs -f

# Rails console
docker compose exec web bundle exec rails console

# Database console
docker compose exec postgres psql -U github_ingest -d github_ingest_development

# Check ingestion stats
docker compose exec web bundle exec rails github:stats

# Manual enrichment pass
docker compose exec web bundle exec rails github:enrich

# Stop everything
docker compose down

# Reset database and volumes
docker compose down -v
```

---

## Configuration

Environment variables are defined in `.env`:

| Variable | Default | Description |
|----------|---------|-------------|
| `GITHUB_EVENTS_URL` | `https://api.github.com/events` | Events API endpoint |
| `GITHUB_POLL_INTERVAL` | `90` | Minimum seconds between polls |
| `GITHUB_MAX_PAGES` | `3` | Max pages to fetch per ingestion |
| `DATABASE_URL` | (see .env) | PostgreSQL connection string |
| `REDIS_URL` | `redis://redis:6379/0` | Redis connection string |
| `MINIO_ENDPOINT` | `http://minio:9000` | MinIO endpoint |

---

## Testing

```bash
docker compose run --rm test
```

The test suite includes:

- **Model specs** — Validations, associations, scopes, business logic
- **Service specs** — Ingestion pipeline, enrichment, rate limiting, error handling
- **Job specs** — Background worker behavior, locking, idempotency
- **Request specs** — API endpoint responses, filtering, pagination

Tests use WebMock to prevent real HTTP calls and FactoryBot for test data generation. SimpleCov reports coverage with an 80% minimum threshold.
