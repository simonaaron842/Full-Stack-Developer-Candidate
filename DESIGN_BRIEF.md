# Design Brief — GitHub Push Event Ingestion Service

## Problem Understanding

The organization needs an internal data pipeline that continuously ingests GitHub Push events from the public API, enriches them with contributor and repository metadata, and stores everything in a queryable format for downstream analysis. The system must run unattended, respect GitHub's unauthenticated rate limits (60 requests/hour), and degrade gracefully under failure conditions rather than crash-looping or corrupting data.

This is fundamentally a **data ingestion and enrichment pipeline** with operational reliability constraints — not a user-facing web application.

## Architecture

```
┌─────────────┐     ┌───────────────┐     ┌────────────┐
│  Sidekiq     │────▶│  GitHub       │────▶│ PostgreSQL │
│  Scheduler   │     │  Public API   │     │            │
│  (cron)      │     └───────────────┘     └────────────┘
└─────────────┘              │                    │
      │                      │              ┌─────┴──────┐
      ▼                      │              │  Queryable │
┌─────────────┐              │              │  API (v1)  │
│  Enrichment │◀─────────────┘              └────────────┘
│  Workers    │
└──────┬──────┘
       │
       ▼
┌─────────────┐
│  MinIO (S3) │
│  Avatars &  │
│  Raw Events │
└─────────────┘
```

### Component Responsibilities

| Component | Role |
|---|---|
| **Sidekiq Scheduler** | Triggers ingestion every 2 minutes via cron; respects GitHub's `X-Poll-Interval` header |
| **EventIngestionService** | Fetches public events, filters PushEvents, upserts actors/repos, persists structured data |
| **GithubClient** | Centralized HTTP layer with rate limit awareness, conditional requests (ETag/304), and retry logic |
| **Enrichment Workers** | Asynchronous Sidekiq jobs that fetch full actor/repo profiles from the API |
| **ObjectStorageService** | Archives raw payloads and contributor avatars to MinIO (S3-compatible) |
| **Rails API** | Read-only JSON endpoints for querying events, actors, repositories, and system health |
| **PostgreSQL** | System of record for all structured and raw event data |
| **Redis** | Job queue backend, distributed locking, and caching layer |

### Why Rails API-Only

Rails provides the right level of structure for this problem: ActiveRecord for schema management and querying, Sidekiq integration for background processing, and a well-understood deployment model. API-only mode eliminates the view layer overhead we don't need. The alternative (Sinatra, Hanami) would require assembling these pieces manually without meaningful benefit.

## Data Model

The schema separates **identity** (actors, repositories) from **activity** (push_events) and **operations** (ingestion_logs, rate_limit_states):

- **actors** — Deduplicated by `github_id`, enriched asynchronously with full profile data
- **repositories** — Deduplicated by `github_id`, enriched with language/star/fork metadata
- **push_events** — Unique by `github_event_id`, stores both structured columns (`ref`, `head`, `before`, `push_id`) and the full `raw_payload` as JSONB
- **ingestion_logs** — Audit trail of every ingestion run with metrics and error details
- **rate_limit_states** — Persistent tracking of GitHub's rate limit headers across restarts

All queryable fields from Story 2 (`repository_id`, `push_id`, `ref`, `head`, `before`) are first-class indexed columns — no JSON parsing required for common queries.

## Rate Limit Strategy

Unauthenticated GitHub API access allows 60 requests per hour. This is the single most important operational constraint.

**Approach:**
1. **Conditional requests** — Every polling request sends `If-None-Match` with the last ETag. GitHub returns `304 Not Modified` without consuming a rate limit unit when no new events exist.
2. **Server-directed polling** — The `X-Poll-Interval` header tells us the minimum wait between requests. We respect this.
3. **Rate limit state persistence** — `remaining`, `limit`, and `reset` timestamps are stored in PostgreSQL and survive restarts.
4. **Safety threshold** — Requests are blocked when fewer than 5 remaining, preventing accidental exhaustion.
5. **Fan-out budgeting** — Enrichment of actors and repositories is deferred to Sidekiq workers with stale-check guards. An actor enriched within the last 24 hours is skipped, preventing redundant API calls.

**Behavior under rate limiting:** The system logs a warning, records the rate-limited status in `ingestion_logs`, and waits for the reset window. No crash-looping, no retries against a known-exhausted limit.

## Durability and Idempotency

- **Unique constraints** on `github_event_id`, `actor.github_id`, and `repository.github_id` prevent duplicate records even under concurrent ingestion or restarts.
- **Upsert-with-rescue** pattern: `find_or_create` with `RecordNotUnique` rescue handles race conditions without transactions.
- **Distributed locking** via Redis prevents overlapping ingestion cycles when Sidekiq schedules overlap.
- **Raw payload retention**: The full event JSON is stored in `push_events.raw_payload` and optionally archived to object storage for long-term audit.

## Object Storage (Extension C)

MinIO provides S3-compatible object storage for:
- **Contributor avatars** — Downloaded once, keyed by `github_id` and content hash, skipped if already stored
- **Raw event archives** — Older events are offloaded from PostgreSQL JSONB to object storage by a scheduled cleanup job

This keeps the primary database lean while maintaining full audit capability.

## Observability (Story 4)

- **Structured JSON logging** via Lograge — every ingestion run, enrichment pass, and failure is logged with machine-parseable context
- **Ingestion audit trail** — `ingestion_logs` table records fetched/persisted/skipped/failed counts, duration, and rate limit state for every run
- **Health endpoint** — `GET /api/v1/health` checks database, Redis, and MinIO connectivity
- **Stats endpoint** — `GET /api/v1/stats` returns event counts, enrichment progress, ingestion history, and rate limit status
- **Sidekiq Web UI** — Mounted at `/sidekiq` for monitoring job queues, retries, and dead jobs

## What I Intentionally Did Not Build

- **Webhook receiver** — The spec calls for polling the public events API, not receiving webhooks. A webhook endpoint would be a natural extension.
- **Authentication/authorization** — This is an internal service. Adding JWT or API key auth would be straightforward but was not in scope.
- **Frontend dashboard** — The API endpoints and Sidekiq UI provide sufficient visibility. A React/Vue dashboard would be a reasonable next step.
- **Full-text search** — PostgreSQL `pg_trgm` or Elasticsearch could support commit message search, but this wasn't required.
- **Event replay/backfill** — The GitHub public events API only retains ~5 pages of recent events. Historical backfill would require a different data source.
- **Multi-tenant isolation** — The system assumes a single organization context.

## Testing Strategy (Extension D)

The test suite is organized in three tiers:

1. **Model specs** — Validate associations, constraints, scopes, and business logic methods
2. **Service specs** — Test the core ingestion and enrichment pipelines with mocked HTTP (WebMock), including edge cases like rate limiting, malformed data, and duplicate handling
3. **Request specs** — Integration tests for all API endpoints verifying response structure and filtering

WebMock prevents real HTTP calls in tests. Factory Bot provides realistic test data. SimpleCov enforces 80% minimum coverage.

## Key Tradeoffs

| Decision | Tradeoff |
|---|---|
| Storing raw payload in PostgreSQL JSONB | Increases row size but eliminates a separate store dependency for recent data |
| 24-hour enrichment TTL | Balances freshness against rate limit budget |
| Sidekiq over ActiveJob | Direct Sidekiq API gives us distributed locks, unique jobs, and scheduler — worth the coupling |
| MinIO over local filesystem | Adds a container but provides S3 compatibility for production portability |
| Cron-based polling over continuous loop | Simpler to reason about, naturally rate-limit-friendly, visible in Sidekiq UI |
