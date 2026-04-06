# frozen_string_literal: true

require "rails_helper"

RSpec.describe IngestEventsJob do
  describe "#perform" do
    let(:redis) { instance_double(Redis) }

    before do
      allow(Sidekiq).to receive(:redis).and_yield(redis)
      create(:rate_limit_state, resource: "core")
    end

    it "acquires a lock before ingesting" do
      allow(redis).to receive(:set).with("github_ingest:running", anything, nx: true, ex: 300).and_return(true)
      allow(redis).to receive(:del)
      allow_any_instance_of(EventIngestionService).to receive(:call).and_return({})

      described_class.new.perform

      expect(redis).to have_received(:set)
    end

    it "skips execution when lock is already held" do
      allow(redis).to receive(:set).and_return(false)

      described_class.new.perform

      expect(redis).not_to have_received(:del) if redis.respond_to?(:del)
    end

    it "releases the lock after completion" do
      allow(redis).to receive(:set).and_return(true)
      allow(redis).to receive(:del)
      allow_any_instance_of(EventIngestionService).to receive(:call).and_return({})

      described_class.new.perform

      expect(redis).to have_received(:del).with("github_ingest:running")
    end

    it "releases the lock even if ingestion fails" do
      allow(redis).to receive(:set).and_return(true)
      allow(redis).to receive(:del)
      allow_any_instance_of(EventIngestionService).to receive(:call).and_raise(StandardError, "boom")

      expect { described_class.new.perform }.to raise_error(StandardError)
      expect(redis).to have_received(:del).with("github_ingest:running")
    end

    it "uses correct lock TTL of 300 seconds" do
      allow(redis).to receive(:set).and_return(true)
      allow(redis).to receive(:del)
      allow_any_instance_of(EventIngestionService).to receive(:call).and_return({})

      described_class.new.perform

      expect(redis).to have_received(:set).with("github_ingest:running", anything, nx: true, ex: 300)
    end
  end
end
