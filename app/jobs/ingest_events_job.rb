# frozen_string_literal: true

class IngestEventsJob < ApplicationJob
  sidekiq_options queue: :critical, retry: 2

  LOCK_KEY = "github_ingest:running"
  LOCK_TTL = 300

  def perform
    locked = Sidekiq.redis { |conn| conn.set(LOCK_KEY, Process.pid, nx: true, ex: LOCK_TTL) }

    unless locked
      Rails.logger.info { "Ingestion already in progress — skipping" }
      return
    end

    begin
      EventIngestionService.new.call
    ensure
      Sidekiq.redis { |conn| conn.del(LOCK_KEY) }
    end
  end
end
