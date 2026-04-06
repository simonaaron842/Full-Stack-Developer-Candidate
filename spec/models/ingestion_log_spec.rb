require "rails_helper"

RSpec.describe IngestionLog do
  describe "validations" do
    it { is_expected.to validate_presence_of(:status) }
    it { is_expected.to validate_inclusion_of(:status).in_array(IngestionLog::STATUSES) }

    it "rejects invalid status values" do
      log = build(:ingestion_log, status: "unknown")
      expect(log).not_to be_valid
    end
  end

  describe "#mark_completed!" do
    it "updates the status to completed with metrics" do
      log = create(:ingestion_log)
      log.mark_completed!(events_fetched: 10, events_persisted: 8)

      expect(log.reload.status).to eq("completed")
      expect(log.events_fetched).to eq(10)
      expect(log.events_persisted).to eq(8)
    end

    it "records duration" do
      log = create(:ingestion_log)
      log.mark_completed!(duration_seconds: 2.5)

      expect(log.reload.duration_seconds).to eq(2.5)
    end
  end

  describe "#mark_failed!" do
    it "updates the status to failed with error message" do
      log = create(:ingestion_log)
      log.mark_failed!("Connection refused")

      expect(log.reload.status).to eq("failed")
      expect(log.error_message).to eq("Connection refused")
    end

    it "handles long error messages" do
      log = create(:ingestion_log)
      long_message = "Error: " + "x" * 1000
      log.mark_failed!(long_message)

      expect(log.reload.error_message).to eq(long_message)
    end
  end

  describe "#mark_rate_limited!" do
    it "updates the status and records reset time" do
      log = create(:ingestion_log)
      reset_at = 1.hour.from_now
      log.mark_rate_limited!(reset_at)

      expect(log.reload.status).to eq("rate_limited")
      expect(log.rate_limit_reset_at).to be_within(1.second).of(reset_at)
    end
  end

  describe "scopes" do
    let!(:completed_log) { create(:ingestion_log, :completed) }
    let!(:failed_log) { create(:ingestion_log, :failed) }
    let!(:rate_limited_log) { create(:ingestion_log, :rate_limited) }

    it ".successful returns completed logs" do
      expect(IngestionLog.successful).to contain_exactly(completed_log)
    end

    it ".failed returns failed logs" do
      expect(IngestionLog.failed).to contain_exactly(failed_log)
    end

    it ".recent orders by created_at descending" do
      old_log = create(:ingestion_log, created_at: 2.days.ago)
      new_log = create(:ingestion_log, created_at: 1.day.from_now)

      expect(IngestionLog.recent.first).to eq(new_log)
      expect(IngestionLog.recent.first.created_at).to be > IngestionLog.recent.second.created_at
    end
  end

  describe "defaults" do
    it "starts with zero counters" do
      log = IngestionLog.create!(status: "started")

      expect(log.events_fetched).to eq(0)
      expect(log.events_persisted).to eq(0)
      expect(log.events_skipped).to eq(0)
      expect(log.events_failed).to eq(0)
      expect(log.api_requests_made).to eq(0)
    end
  end
end
