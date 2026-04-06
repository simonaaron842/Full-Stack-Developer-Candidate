# frozen_string_literal: true

namespace :github do
  desc "Run a single ingestion cycle against the GitHub Public Events API"
  task ingest: :environment do
    logger = Logger.new($stdout)
    logger.formatter = proc do |severity, datetime, _progname, msg|
      "[#{datetime.strftime('%Y-%m-%d %H:%M:%S')}] #{severity} -- #{msg}\n"
    end
    Rails.logger = logger

    logger.info "Starting GitHub PushEvent ingestion..."

    totals = EventIngestionService.new(logger: logger).call

    logger.info "Ingestion summary:"
    logger.info "  Events fetched:   #{totals[:fetched]}"
    logger.info "  Events persisted: #{totals[:persisted]}"
    logger.info "  Events skipped:   #{totals[:skipped]}"
    logger.info "  Events failed:    #{totals[:failed]}"
    logger.info "  API requests:     #{totals[:api_requests]}"
    logger.info "Done."
  end

  desc "Enrich all actors and repositories that need updating"
  task enrich: :environment do
    logger = Logger.new($stdout)
    Rails.logger = logger

    actors = Actor.needing_enrichment.limit(20)
    repos = Repository.needing_enrichment.limit(20)

    logger.info "Enriching #{actors.count} actors and #{repos.count} repositories"

    actors.find_each { |actor| EnrichActorJob.perform_async(actor.id) }
    repos.find_each { |repo| EnrichRepositoryJob.perform_async(repo.id) }

    logger.info "Enrichment jobs enqueued."
  end

  desc "Display current system statistics"
  task stats: :environment do
    puts "=== GitHub Ingest Statistics ==="
    puts "Push Events: #{PushEvent.count} (#{PushEvent.enriched.count} enriched)"
    puts "Actors:      #{Actor.count} (#{Actor.where.not(last_enriched_at: nil).count} enriched)"
    puts "Repositories: #{Repository.count} (#{Repository.where.not(last_enriched_at: nil).count} enriched)"
    puts ""

    state = RateLimitState.for("core")
    puts "Rate Limit: #{state.remaining}/#{state.limit_ceiling} remaining"
    puts "Resets at:  #{state.resets_at}"
    puts ""

    last_log = IngestionLog.recent.first
    if last_log
      puts "Last Ingestion: #{last_log.status} at #{last_log.created_at}"
      puts "  Fetched: #{last_log.events_fetched}, Persisted: #{last_log.events_persisted}"
    end
  end
end
