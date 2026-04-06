require "rails_helper"

RSpec.describe "Api::V1::Repositories" do
  describe "GET /api/v1/repositories" do
    it "returns paginated repositories" do
      create_list(:repository, 3)

      get "/api/v1/repositories"

      expect(response).to have_http_status(:ok)

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(3)
      expect(body["meta"]["total"]).to eq(3)
    end

    it "respects per_page parameter" do
      create_list(:repository, 5)

      get "/api/v1/repositories", params: { per_page: 2 }

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(2)
      expect(body["meta"]["total_pages"]).to eq(3)
    end

    it "filters by language" do
      create(:repository, :enriched, language: "Ruby")
      create(:repository, :enriched, language: "Python")

      get "/api/v1/repositories", params: { language: "Ruby" }

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(1)
      expect(body["data"].first["language"]).to eq("Ruby")
    end

    it "searches by name" do
      create(:repository, name: "rails/rails")
      create(:repository, name: "sinatra/sinatra")

      get "/api/v1/repositories", params: { search: "rails" }

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(1)
      expect(body["data"].first["name"]).to eq("rails/rails")
    end

    it "performs case-insensitive search" do
      create(:repository, name: "Rails/Rails")

      get "/api/v1/repositories", params: { search: "rails" }

      body = Oj.load(response.body)
      expect(body["data"].size).to eq(1)
    end

    it "returns proper repository structure" do
      create(:repository)

      get "/api/v1/repositories"

      body = Oj.load(response.body)
      data = body["data"].first

      expect(data).to include("id", "github_id", "name", "full_name", "language", "enriched", "push_event_count")
    end

    it "includes correct push_event_count" do
      repo = create(:repository)
      create_list(:push_event, 3, repository: repo)

      get "/api/v1/repositories"

      body = Oj.load(response.body)
      expect(body["data"].first["push_event_count"]).to eq(3)
    end

    it "returns empty data when no repositories exist" do
      get "/api/v1/repositories"

      body = Oj.load(response.body)
      expect(body["data"]).to be_empty
      expect(body["meta"]["total"]).to eq(0)
    end
  end

  describe "GET /api/v1/repositories/:id" do
    it "returns repository detail with recent push events" do
      repo = create(:repository, :enriched)
      create_list(:push_event, 3, repository: repo)

      get "/api/v1/repositories/#{repo.id}"

      expect(response).to have_http_status(:ok)

      body = Oj.load(response.body)
      expect(body["data"]["name"]).to eq(repo.name)
      expect(body["data"]["description"]).to be_present
      expect(body["data"]["stargazers_count"]).to be_present
      expect(body["data"]["forks_count"]).to be_present
      expect(body["data"]["last_enriched_at"]).to be_present
      expect(body["recent_push_events"].size).to eq(3)
    end

    it "includes actor_login in recent push events" do
      repo = create(:repository)
      create(:push_event, repository: repo)

      get "/api/v1/repositories/#{repo.id}"

      body = Oj.load(response.body)
      event = body["recent_push_events"].first
      expect(event["actor_login"]).to be_present
    end

    it "limits recent push events to 10" do
      repo = create(:repository)
      create_list(:push_event, 15, repository: repo)

      get "/api/v1/repositories/#{repo.id}"

      body = Oj.load(response.body)
      expect(body["recent_push_events"].size).to eq(10)
    end

    it "returns 404 for non-existent repository" do
      get "/api/v1/repositories/0"

      expect(response).to have_http_status(:not_found)
    end
  end
end
