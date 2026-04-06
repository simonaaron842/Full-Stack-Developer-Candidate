require "rails_helper"

RSpec.describe "Api::V1::Stats" do
  describe "GET /api/v1/stats" do
    before do
      create(:rate_limit_state, resource: "core")
    end

    it "returns system statistics" do
      create_list(:push_event, 5)
      create(:ingestion_log, :completed)

      get "/api/v1/stats"

      expect(response).to have_http_status(:ok)

      body = Oj.load(response.body)
      expect(body["push_events"]["total"]).to eq(5)
      expect(body["ingestion"]["successful"]).to eq(1)
      expect(body["rate_limit"]).to be_present
    end

    it "includes actor and repository counts" do
      create_list(:actor, 3)
      create(:actor, :enriched)
      create_list(:repository, 2)

      get "/api/v1/stats"

      body = Oj.load(response.body)
      expect(body["actors"]["total"]).to eq(4)
      expect(body["actors"]["enriched"]).to eq(1)
      expect(body["repositories"]["total"]).to eq(2)
    end

    it "includes enrichment breakdown for push events" do
      create_list(:push_event, 3)
      create(:push_event, :enriched)

      get "/api/v1/stats"

      body = Oj.load(response.body)
      expect(body["push_events"]["enriched"]).to eq(1)
      expect(body["push_events"]["pending_enrichment"]).to eq(3)
    end

    it "includes rate limit information" do
      get "/api/v1/stats"

      body = Oj.load(response.body)
      expect(body["rate_limit"]["remaining"]).to be_present
      expect(body["rate_limit"]["limit"]).to be_present
      expect(body["rate_limit"]["poll_interval"]).to be_present
    end

    it "includes last ingestion summary" do
      create(:ingestion_log, :completed)

      get "/api/v1/stats"

      body = Oj.load(response.body)
      last_run = body["ingestion"]["last_run"]
      expect(last_run["status"]).to eq("completed")
      expect(last_run["events_fetched"]).to be_present
      expect(last_run["events_persisted"]).to be_present
    end

    it "handles no ingestion history" do
      get "/api/v1/stats"

      body = Oj.load(response.body)
      expect(body["ingestion"]["last_run"]).to be_nil
    end

    it "includes language breakdown for repositories" do
      create(:repository, :enriched, language: "Ruby")
      create(:repository, :enriched, language: "Ruby")
      create(:repository, :enriched, language: "Python")

      get "/api/v1/stats"

      body = Oj.load(response.body)
      expect(body["repositories"]["languages"]["Ruby"]).to eq(2)
      expect(body["repositories"]["languages"]["Python"]).to eq(1)
    end

    it "includes timestamp" do
      get "/api/v1/stats"

      body = Oj.load(response.body)
      expect(body["timestamp"]).to be_present
    end
  end
end
