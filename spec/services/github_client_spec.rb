# frozen_string_literal: true

require "rails_helper"

RSpec.describe GithubClient do
  let(:client) { described_class.new }

  before do
    create(:rate_limit_state, resource: "core", remaining: 50, resets_at: 1.hour.from_now)
  end

  describe "#fetch_events" do
    it "returns parsed events from the GitHub API" do
      events = [build_github_push_event, build_github_push_event]
      stub_github_events_api(events: events)

      result = client.fetch_events
      expect(result[:status]).to eq(:ok)
      expect(result[:events].size).to eq(2)
    end

    it "returns not_modified when API returns 304" do
      stub_github_events_api(status: 304)

      result = client.fetch_events
      expect(result[:status]).to eq(:not_modified)
      expect(result[:events]).to be_empty
    end

    it "raises RateLimitExceeded when remaining is too low" do
      RateLimitState.for("core").update!(remaining: 2, resets_at: 1.hour.from_now)

      expect { client.fetch_events }.to raise_error(GithubClient::RateLimitExceeded)
    end

    it "updates rate limit state from response headers" do
      stub_github_events_api(
        events: [],
        headers: { "x-ratelimit-remaining" => "30", "x-ratelimit-reset" => (Time.now.to_i + 1800).to_s }
      )

      client.fetch_events
      state = RateLimitState.for("core")
      expect(state.remaining).to eq(30)
    end

    it "sends ETag only for page 1" do
      RateLimitState.for("core").update!(last_etag: "W/\"test-etag\"")
      stub_github_events_api(events: [])

      client.fetch_events(page: 1)
      expect(WebMock).to have_requested(:get, /events/).with(
        headers: { "If-None-Match" => "W/\"test-etag\"" }
      )
    end

    it "does not send ETag for page 2" do
      RateLimitState.for("core").update!(last_etag: "W/\"test-etag\"")
      stub_github_events_api(events: [])

      client.fetch_events(page: 2)
      expect(WebMock).to have_requested(:get, /events/).with { |req|
        req.headers["If-None-Match"].nil?
      }
    end

    it "raises ApiError for unexpected status codes" do
      stub_github_events_api(status: 500)

      expect { client.fetch_events }.to raise_error(GithubClient::ApiError, /500/)
    end

    it "raises RateLimitExceeded on 403 responses" do
      stub_request(:get, /api\.github\.com\/events/)
        .to_return(
          status: 403,
          body: '{"message":"rate limit exceeded"}',
          headers: {
            "x-ratelimit-remaining" => "0",
            "x-ratelimit-reset" => (Time.now.to_i + 3600).to_s,
            "content-type" => "application/json"
          }
        )

      expect { client.fetch_events }.to raise_error(GithubClient::RateLimitExceeded)
    end

    it "reloads rate limit state before each request" do
      RateLimitState.where(resource: "core").update_all(remaining: 2)

      expect { client.fetch_events }.to raise_error(GithubClient::RateLimitExceeded)
    end
  end

  describe "#fetch_resource" do
    it "returns parsed data from a given URL" do
      user_data = build_github_user(login: "octocat")
      stub_github_user_api(login: "octocat", data: user_data)

      result = client.fetch_resource("https://api.github.com/users/octocat")
      expect(result["login"]).to eq("octocat")
    end

    it "returns nil for 404 responses" do
      stub_request(:get, "https://api.github.com/users/ghost")
        .to_return(status: 404, body: "{}", headers: {
          "x-ratelimit-remaining" => "50",
          "x-ratelimit-reset" => (Time.now.to_i + 3600).to_s,
          "content-type" => "application/json"
        })

      result = client.fetch_resource("https://api.github.com/users/ghost")
      expect(result).to be_nil
    end

    it "raises ApiError for server errors" do
      stub_request(:get, "https://api.github.com/users/error")
        .to_return(status: 502, body: "Bad Gateway", headers: {
          "x-ratelimit-remaining" => "50",
          "x-ratelimit-reset" => (Time.now.to_i + 3600).to_s
        })

      expect { client.fetch_resource("https://api.github.com/users/error") }
        .to raise_error(GithubClient::ApiError, /502/)
    end
  end

  describe "#fetch_binary" do
    it "returns body and content_type for successful responses" do
      stub_request(:get, "https://avatars.githubusercontent.com/u/1")
        .to_return(status: 200, body: "binary_data", headers: { "content-type" => "image/png" })

      result = client.fetch_binary("https://avatars.githubusercontent.com/u/1")
      expect(result[:body]).to eq("binary_data")
      expect(result[:content_type]).to eq("image/png")
    end

    it "returns nil for failed responses" do
      stub_request(:get, "https://avatars.githubusercontent.com/u/999")
        .to_return(status: 404)

      result = client.fetch_binary("https://avatars.githubusercontent.com/u/999")
      expect(result).to be_nil
    end
  end
end
