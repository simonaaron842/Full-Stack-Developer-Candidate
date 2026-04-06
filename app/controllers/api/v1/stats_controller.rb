# frozen_string_literal: true

module Api
  module V1
    class StatsController < ApplicationController
      def show
        render json: {
          push_events: push_event_stats,
          actors: actor_stats,
          repositories: repository_stats,
          ingestion: ingestion_stats,
          rate_limit: rate_limit_summary,
          timestamp: Time.current.iso8601
        }
      end

      private

      def push_event_stats
        {
          total: PushEvent.count,
          enriched: PushEvent.enriched.count,
          pending_enrichment: PushEvent.pending_enrichment.count,
          last_ingested_at: PushEvent.maximum(:created_at)&.iso8601
        }
      end

      def actor_stats
        {
          total: Actor.count,
          enriched: Actor.where.not(last_enriched_at: nil).count
        }
      end

      def repository_stats
        {
          total: Repository.count,
          enriched: Repository.where.not(last_enriched_at: nil).count,
          languages: Repository.where.not(language: nil).group(:language).count
        }
      end

      def ingestion_stats
        {
          total_runs: IngestionLog.count,
          successful: IngestionLog.successful.count,
          failed: IngestionLog.failed.count,
          last_run: last_ingestion_summary
        }
      end

      def last_ingestion_summary
        log = IngestionLog.recent.first
        return nil unless log

        {
          status: log.status,
          events_fetched: log.events_fetched,
          events_persisted: log.events_persisted,
          duration_seconds: log.duration_seconds,
          ran_at: log.created_at.iso8601
        }
      end

      def rate_limit_summary
        state = RateLimitState.for("core")
        {
          remaining: state.remaining,
          limit: state.limit_ceiling,
          resets_at: state.resets_at&.iso8601,
          poll_interval: state.server_poll_interval
        }
      end
    end
  end
end
