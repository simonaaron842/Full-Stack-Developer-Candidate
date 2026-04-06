require "rails_helper"

RSpec.describe EventIngestionService do
  let(:client) { instance_double(GithubClient) }
  let(:service) { described_class.new(client: client) }

  let(:push_event_data) { build_github_push_event }
  let(:watch_event_data) { { "id" => "999", "type" => "WatchEvent", "actor" => { "id" => 1 }, "repo" => { "id" => 1 } } }

  before do
    create(:rate_limit_state, resource: "core")
  end

  describe "#call" do
    it "persists PushEvents from the API response" do
      allow(client).to receive(:fetch_events).and_return(
        { events: [push_event_data], headers: {}, status: :ok }
      )

      result = service.call

      expect(result[:persisted]).to eq(1)
      expect(PushEvent.count).to eq(1)
    end

    it "filters out non-PushEvent events" do
      allow(client).to receive(:fetch_events)
        .with(page: 1, per_page: 100).and_return({ events: [push_event_data, watch_event_data], headers: {}, status: :ok })
      allow(client).to receive(:fetch_events)
        .with(page: 2, per_page: 100).and_return({ events: [], headers: {}, status: :ok })

      result = service.call

      expect(result[:fetched]).to eq(1)
      expect(result[:persisted]).to eq(1)
    end

    it "skips duplicate events based on github_event_id" do
      actor = create(:actor, github_id: push_event_data["actor"]["id"], login: push_event_data["actor"]["login"])
      repo = create(:repository, github_id: push_event_data["repo"]["id"], name: push_event_data["repo"]["name"])
      create(:push_event,
        github_event_id: push_event_data["id"],
        push_id: push_event_data["payload"]["push_id"],
        actor: actor,
        repository: repo
      )

      allow(client).to receive(:fetch_events)
        .with(page: 1, per_page: 100).and_return({ events: [push_event_data], headers: {}, status: :ok })
      allow(client).to receive(:fetch_events)
        .with(page: 2, per_page: 100).and_return({ events: [], headers: {}, status: :ok })

      result = service.call
      expect(result[:skipped]).to eq(1)
      expect(result[:persisted]).to eq(0)
    end

    it "creates associated actor and repository records" do
      allow(client).to receive(:fetch_events).and_return(
        { events: [push_event_data], headers: {}, status: :ok }
      )

      service.call

      expect(Actor.count).to eq(1)
      expect(Repository.count).to eq(1)
      expect(Actor.first.github_id).to eq(push_event_data["actor"]["id"])
      expect(Repository.first.github_id).to eq(push_event_data["repo"]["id"])
    end

    it "reuses existing actor and repository records" do
      actor = create(:actor, github_id: push_event_data["actor"]["id"], login: push_event_data["actor"]["login"])
      repo = create(:repository, github_id: push_event_data["repo"]["id"], name: push_event_data["repo"]["name"])

      allow(client).to receive(:fetch_events).and_return(
        { events: [push_event_data], headers: {}, status: :ok }
      )

      service.call

      expect(Actor.count).to eq(1)
      expect(Repository.count).to eq(1)
      expect(PushEvent.first.actor).to eq(actor)
      expect(PushEvent.first.repository).to eq(repo)
    end

    it "creates an ingestion log with metrics" do
      allow(client).to receive(:fetch_events).and_return(
        { events: [push_event_data], headers: {}, status: :ok }
      )

      service.call

      log = IngestionLog.last
      expect(log.status).to eq("completed")
      expect(log.events_persisted).to eq(1)
      expect(log.duration_seconds).to be > 0
    end

    it "handles rate limiting gracefully" do
      allow(client).to receive(:fetch_events)
        .and_raise(GithubClient::RateLimitExceeded, "Rate limited")

      result = service.call

      log = IngestionLog.last
      expect(log.status).to eq("rate_limited")
    end

    it "stops pagination when receiving 304 Not Modified" do
      allow(client).to receive(:fetch_events).and_return(
        { events: [], headers: {}, status: :not_modified }
      )

      service.call

      expect(client).to have_received(:fetch_events).once
    end

    it "stops pagination when a page returns empty events" do
      allow(client).to receive(:fetch_events)
        .with(page: 1, per_page: 100).and_return({ events: [push_event_data], headers: {}, status: :ok })
      allow(client).to receive(:fetch_events)
        .with(page: 2, per_page: 100).and_return({ events: [], headers: {}, status: :ok })

      service.call

      expect(client).to have_received(:fetch_events).twice
    end

    it "handles malformed event data without crashing" do
      malformed_event = push_event_data.merge("payload" => nil)

      allow(client).to receive(:fetch_events)
        .with(page: 1, per_page: 100).and_return({ events: [malformed_event], headers: {}, status: :ok })
      allow(client).to receive(:fetch_events)
        .with(page: 2, per_page: 100).and_return({ events: [], headers: {}, status: :ok })

      result = service.call
      expect(result[:failed]).to eq(1)
    end

    it "enqueues enrichment jobs for new actors and repositories" do
      allow(client).to receive(:fetch_events).and_return(
        { events: [push_event_data], headers: {}, status: :ok }
      )

      service.call

      expect(EnrichActorJob.jobs.size).to eq(1)
      expect(EnrichRepositoryJob.jobs.size).to eq(1)
    end

    it "does not enqueue enrichment for recently enriched actors" do
      actor = create(:actor, :enriched, github_id: push_event_data["actor"]["id"], login: push_event_data["actor"]["login"])

      allow(client).to receive(:fetch_events).and_return(
        { events: [push_event_data], headers: {}, status: :ok }
      )

      service.call

      expect(EnrichActorJob.jobs.size).to eq(0)
    end

    it "stores structured push event fields" do
      allow(client).to receive(:fetch_events).and_return(
        { events: [push_event_data], headers: {}, status: :ok }
      )

      service.call

      event = PushEvent.first
      payload = push_event_data["payload"]
      expect(event.ref).to eq(payload["ref"])
      expect(event.head).to eq(payload["head"])
      expect(event.before).to eq(payload["before"])
      expect(event.push_id).to eq(payload["push_id"])
      expect(event.raw_payload).to be_present
    end

    it "records api_requests count" do
      allow(client).to receive(:fetch_events).and_return(
        { events: [], headers: {}, status: :not_modified }
      )

      service.call

      log = IngestionLog.last
      expect(log.api_requests_made).to eq(1)
    end

    it "marks ingestion as failed on unexpected errors" do
      allow(client).to receive(:fetch_events).and_raise(StandardError, "Network error")

      expect { service.call }.to raise_error(StandardError, "Network error")

      log = IngestionLog.last
      expect(log.status).to eq("failed")
      expect(log.error_message).to eq("Network error")
    end

    it "processes multiple events from a single page" do
      event1 = build_github_push_event
      event2 = build_github_push_event

      allow(client).to receive(:fetch_events).and_return(
        { events: [event1, event2], headers: {}, status: :ok }
      )

      result = service.call
      expect(result[:persisted]).to eq(2)
      expect(PushEvent.count).to eq(2)
    end

    it "respects poll_interval from headers" do
      allow(client).to receive(:fetch_events).and_return(
        { events: [push_event_data], headers: { "x-poll-interval" => "120" }, status: :ok }
      )

      service.call

      log = IngestionLog.last
      expect(log.poll_interval).to eq(120)
    end
  end
end
