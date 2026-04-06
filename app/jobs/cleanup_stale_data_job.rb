# frozen_string_literal: true

class CleanupStaleDataJob < ApplicationJob
  sidekiq_options queue: :low, retry: 1

  RETENTION_DAYS = 30
  BATCH_SIZE = 500

  def perform
    cutoff = RETENTION_DAYS.days.ago

    archived_count = archive_old_events(cutoff)
    pruned_count = prune_old_ingestion_logs(cutoff)

    Rails.logger.info {
      "Cleanup complete: archived #{archived_count} events, pruned #{pruned_count} ingestion logs"
    }
  end

  private

  def archive_old_events(cutoff)
    count = 0
    PushEvent.where(raw_payload_storage_key: nil)
             .where(github_created_at: ...cutoff)
             .find_each(batch_size: BATCH_SIZE) do |event|
      ArchiveRawEventJob.perform_async(event.id)
      count += 1
    end
    count
  end

  def prune_old_ingestion_logs(cutoff)
    IngestionLog.where(created_at: ...cutoff).delete_all
  end
end
