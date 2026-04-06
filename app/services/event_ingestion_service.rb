# frozen_string_literal: true

class EventIngestionService
  DEFAULT_MAX_PAGES = 3
  DEFAULT_PER_PAGE = 100

  def initialize(client: GithubClient.new, logger: Rails.logger)
    @client = client
    @logger = logger
    @max_pages = ENV.fetch("GITHUB_MAX_PAGES", DEFAULT_MAX_PAGES).to_i
  end

  def call
    log = IngestionLog.create!(status: "started")
    start_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    totals = { fetched: 0, persisted: 0, skipped: 0, failed: 0, api_requests: 0 }

    begin
      ingest_pages(totals, log)
      complete_ingestion(log, totals, start_time)
      totals
    rescue GithubClient::RateLimitExceeded => e
      log.mark_rate_limited!(RateLimitState.for("core").resets_at)
      @logger.warn { "Ingestion halted due to rate limiting: #{e.message}" }
      totals
    rescue StandardError => e
      log.mark_failed!(e.message)
      @logger.error { "Ingestion failed: #{e.class} — #{e.message}" }
      raise
    end
  end

  private

  def ingest_pages(totals, log)
    (1..@max_pages).each do |page|
      result = @client.fetch_events(page: page, per_page: DEFAULT_PER_PAGE)
      totals[:api_requests] += 1

      break if result[:status] == :not_modified
      break if result[:events].empty?

      process_page(result[:events], totals)
      update_poll_interval(log, result[:headers])
    end
  end

  def process_page(events, totals)
    push_events = events.select { |e| e["type"] == "PushEvent" }
    totals[:fetched] += push_events.size

    @logger.info { "Found #{push_events.size} PushEvents out of #{events.size} total events" }

    push_events.each { |event_data| process_event(event_data, totals) }
  end

  def process_event(event_data, totals)
    github_event_id = event_data["id"]

    if PushEvent.exists?(github_event_id: github_event_id)
      totals[:skipped] += 1
      return
    end

    actor = find_or_create_actor!(event_data["actor"])
    repository = find_or_create_repository!(event_data["repo"])
    payload = event_data["payload"] || {}

    PushEvent.create!(
      github_event_id: github_event_id,
      push_id: payload["push_id"],
      actor: actor,
      repository: repository,
      ref: payload["ref"],
      head: payload["head"],
      before: payload["before"],
      size: payload["size"].to_i,
      distinct_size: payload["distinct_size"].to_i,
      commits: payload["commits"] || [],
      raw_payload: event_data,
      github_created_at: Time.zone.parse(event_data["created_at"])
    )

    totals[:persisted] += 1
    schedule_enrichment(actor, repository)
  rescue ActiveRecord::RecordNotUnique
    totals[:skipped] += 1
  rescue StandardError => e
    totals[:failed] += 1
    @logger.error { "Failed to process event #{event_data['id']}: #{e.class} — #{e.message}" }
  end

  def find_or_create_actor!(actor_data)
    Actor.find_or_create_by!(github_id: actor_data["id"]) do |actor|
      actor.login = actor_data["login"]
      actor.display_login = actor_data["display_login"]
      actor.url = actor_data["url"]
      actor.avatar_url = actor_data["avatar_url"]
      actor.gravatar_id = actor_data["gravatar_id"]
    end
  rescue ActiveRecord::RecordNotUnique
    retry
  end

  def find_or_create_repository!(repo_data)
    Repository.find_or_create_by!(github_id: repo_data["id"]) do |repo|
      repo.name = repo_data["name"]
      repo.url = repo_data["url"]
    end
  rescue ActiveRecord::RecordNotUnique
    retry
  end

  def schedule_enrichment(actor, repository)
    EnrichActorJob.perform_async(actor.id) if actor.stale?
    EnrichRepositoryJob.perform_async(repository.id) if repository.stale?
  end

  def complete_ingestion(log, totals, start_time)
    duration = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start_time
    log.mark_completed!(
      events_fetched: totals[:fetched],
      events_persisted: totals[:persisted],
      events_skipped: totals[:skipped],
      events_failed: totals[:failed],
      api_requests_made: totals[:api_requests],
      duration_seconds: duration.round(2)
    )

    @logger.info {
      "Ingestion complete: #{totals[:persisted]} persisted, #{totals[:skipped]} skipped, " \
      "#{totals[:failed]} failed (#{duration.round(2)}s)"
    }
  end

  def update_poll_interval(log, headers)
    poll_interval = headers&.dig("x-poll-interval")&.to_i
    log.update!(poll_interval: poll_interval) if poll_interval
  end
end
