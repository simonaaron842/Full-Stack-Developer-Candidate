require "rails_helper"

RSpec.describe "Api::V1::Actors" do
  describe "GET /api/v1/actors" do
    it "returns paginated actors" do
      create_list(:actor, 3)

      get "/api/v1/actors"

      expect(response).to have_http_status(:ok)

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(3)
      expect(body["meta"]["total"]).to eq(3)
    end

    it "respects per_page parameter" do
      create_list(:actor, 5)

      get "/api/v1/actors", params: { per_page: 2 }

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(2)
      expect(body["meta"]["total_pages"]).to eq(3)
    end

    it "searches actors by login" do
      create(:actor, login: "octocat")
      create(:actor, login: "other_user")

      get "/api/v1/actors", params: { search: "octo" }

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(1)
      expect(body["data"].first["login"]).to eq("octocat")
    end

    it "performs case-insensitive search" do
      create(:actor, login: "OctoCat")

      get "/api/v1/actors", params: { search: "octocat" }

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(1)
    end

    it "returns proper actor structure" do
      create(:actor)

      get "/api/v1/actors"

      body = Oj.load(response.body)
      data = body["data"].first

      expect(data).to include("id", "github_id", "login", "avatar_url", "enriched", "push_event_count")
    end

    it "includes correct push_event_count" do
      actor = create(:actor)
      create_list(:push_event, 3, actor: actor)

      get "/api/v1/actors"

      body = Oj.load(response.body)
      expect(body["data"].first["push_event_count"]).to eq(3)
    end

    it "returns empty data when no actors exist" do
      get "/api/v1/actors"

      body = Oj.load(response.body)
      expect(body["data"]).to be_empty
      expect(body["meta"]["total"]).to eq(0)
    end
  end

  describe "GET /api/v1/actors/:id" do
    it "returns actor detail with recent push events" do
      actor = create(:actor, :enriched)
      create_list(:push_event, 3, actor: actor)

      get "/api/v1/actors/#{actor.id}"

      expect(response).to have_http_status(:ok)

      body = Oj.load(response.body)
      expect(body["data"]["login"]).to eq(actor.login)
      expect(body["data"]["display_login"]).to be_present
      expect(body["data"]["url"]).to be_present
      expect(body["data"]["last_enriched_at"]).to be_present
      expect(body["recent_push_events"].size).to eq(3)
    end

    it "limits recent push events to 10" do
      actor = create(:actor)
      create_list(:push_event, 15, actor: actor)

      get "/api/v1/actors/#{actor.id}"

      body = Oj.load(response.body)
      expect(body["recent_push_events"].size).to eq(10)
    end

    it "returns 404 for non-existent actor" do
      get "/api/v1/actors/0"

      expect(response).to have_http_status(:not_found)
    end
  end
end
