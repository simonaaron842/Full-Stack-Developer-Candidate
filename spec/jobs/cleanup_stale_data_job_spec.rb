require "rails_helper"

RSpec.describe CleanupStaleDataJob do
  describe "#perform" do
    it "enqueues archive jobs for old un-archived events" do
      old_event = create(:push_event, github_created_at: 60.days.ago)
      recent_event = create(:push_event, github_created_at: 1.day.ago)

      described_class.new.perform

      expect(ArchiveRawEventJob.jobs.size).to eq(1)
      expect(ArchiveRawEventJob.jobs.first["args"]).to eq([old_event.id])
    end

    it "skips already-archived old events" do
      create(:push_event, :archived, github_created_at: 60.days.ago)

      described_class.new.perform

      expect(ArchiveRawEventJob.jobs.size).to eq(0)
    end

    it "deletes old ingestion logs" do
      old_log = create(:ingestion_log, :completed, created_at: 60.days.ago)
      recent_log = create(:ingestion_log, :completed, created_at: 1.day.ago)

      described_class.new.perform

      expect(IngestionLog.exists?(old_log.id)).to be false
      expect(IngestionLog.exists?(recent_log.id)).to be true
    end

    it "does not delete recent ingestion logs" do
      create(:ingestion_log, :completed, created_at: 15.days.ago)

      expect { described_class.new.perform }.not_to change(IngestionLog, :count)
    end
  end
end
