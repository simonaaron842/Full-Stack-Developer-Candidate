require "rails_helper"

RSpec.describe "Api::V1::PushEvents" do
  describe "GET /api/v1/push_events" do
    it "returns paginated push events" do
      create_list(:push_event, 3)

      get "/api/v1/push_events"

      expect(response).to have_http_status(:ok)

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(3)
      expect(body["meta"]["total"]).to eq(3)
      expect(body["meta"]["page"]).to eq(1)
      expect(body["meta"]["total_pages"]).to eq(1)
    end

    it "respects per_page parameter" do
      create_list(:push_event, 5)

      get "/api/v1/push_events", params: { per_page: 2 }

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(2)
      expect(body["meta"]["total"]).to eq(5)
      expect(body["meta"]["total_pages"]).to eq(3)
    end

    it "respects page parameter" do
      create_list(:push_event, 5)

      get "/api/v1/push_events", params: { per_page: 2, page: 2 }

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(2)
      expect(body["meta"]["page"]).to eq(2)
    end

    it "filters events by repository" do
      repo = create(:repository)
      create(:push_event, repository: repo)
      create(:push_event)

      get "/api/v1/push_events", params: { repository_id: repo.id }

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(1)
    end

    it "filters events by actor" do
      actor = create(:actor)
      create(:push_event, actor: actor)
      create(:push_event)

      get "/api/v1/push_events", params: { actor_id: actor.id }

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(1)
    end

    it "filters enriched events" do
      create(:push_event, :enriched)
      create(:push_event)

      get "/api/v1/push_events", params: { enriched: "true" }

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(1)
      expect(body["data"].first["enriched"]).to be true
    end

    it "filters by since parameter" do
      create(:push_event, github_created_at: 5.days.ago)
      recent = create(:push_event, github_created_at: 1.hour.ago)

      get "/api/v1/push_events", params: { since: 1.day.ago.iso8601 }

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(1)
      expect(body["data"].first["id"]).to eq(recent.id)
    end

    it "returns proper event structure" do
      event = create(:push_event)

      get "/api/v1/push_events"

      body = Oj.load(response.body)
      data = body["data"].first

      expect(data).to include(
        "id", "github_event_id", "push_id", "ref", "branch",
        "head", "before", "size", "distinct_size", "commit_count",
        "enriched", "github_created_at"
      )
      expect(data["actor"]).to include("id", "github_id", "login", "avatar_url")
      expect(data["repository"]).to include("id", "github_id", "name")
    end

    it "orders events by github_created_at descending" do
      old = create(:push_event, github_created_at: 2.days.ago)
      recent = create(:push_event, github_created_at: 1.hour.ago)

      get "/api/v1/push_events"

      body = Oj.load(response.body)
      expect(body["data"].first["id"]).to eq(recent.id)
      expect(body["data"].last["id"]).to eq(old.id)
    end

    it "handles invalid since parameter gracefully" do
      get "/api/v1/push_events", params: { since: "not-a-date" }

      expect(response).to have_http_status(:ok)
    end
  end

  describe "GET /api/v1/push_events/:id" do
    it "returns a single push event with raw payload" do
      event = create(:push_event)

      get "/api/v1/push_events/#{event.id}"

      expect(response).to have_http_status(:ok)

      body = Oj.load(response.body)
      expect(body["data"]["github_event_id"]).to eq(event.github_event_id)
      expect(body["data"]["raw_payload"]).to be_present
      expect(body["data"]["commits"]).to be_present
    end

    it "returns 404 for non-existent event" do
      get "/api/v1/push_events/0"

      expect(response).to have_http_status(:not_found)

      body = Oj.load(response.body)
      expect(body["error"]).to be_present
    end
  end
end
