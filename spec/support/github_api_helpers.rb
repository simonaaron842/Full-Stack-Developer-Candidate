module GithubApiHelpers
  def stub_github_events_api(events: [], status: 200, headers: {})
    default_headers = {
      "x-ratelimit-limit" => "60",
      "x-ratelimit-remaining" => "55",
      "x-ratelimit-reset" => (Time.now.to_i + 3600).to_s,
      "x-poll-interval" => "60",
      "etag" => "W/\"test-etag-#{SecureRandom.hex(4)}\""
    }.merge(headers)

    stub_request(:get, %r{api\.github\.com/events})
      .to_return(
        status: status,
        body: Oj.dump(events),
        headers: default_headers.merge("content-type" => "application/json")
      )
  end

  def stub_github_user_api(login:, data: nil)
    response_data = data || build_github_user(login: login)

    stub_request(:get, %r{api\.github\.com/users/#{login}})
      .to_return(
        status: 200,
        body: Oj.dump(response_data),
        headers: rate_limit_headers.merge("content-type" => "application/json")
      )
  end

  def stub_github_repo_api(name:, data: nil)
    response_data = data || build_github_repo(name: name)

    stub_request(:get, %r{api\.github\.com/repos/#{name}})
      .to_return(
        status: 200,
        body: Oj.dump(response_data),
        headers: rate_limit_headers.merge("content-type" => "application/json")
      )
  end

  def stub_github_rate_limited
    stub_request(:get, %r{api\.github\.com})
      .to_return(
        status: 403,
        body: Oj.dump({ message: "API rate limit exceeded" }),
        headers: {
          "x-ratelimit-remaining" => "0",
          "x-ratelimit-reset" => (Time.now.to_i + 3600).to_s,
          "content-type" => "application/json"
        }
      )
  end

  def build_github_push_event(overrides = {})
    id = overrides[:id] || SecureRandom.random_number(10**18).to_s
    {
      "id" => id,
      "type" => "PushEvent",
      "actor" => {
        "id" => overrides.dig(:actor, :id) || rand(100_000),
        "login" => overrides.dig(:actor, :login) || "testuser",
        "display_login" => overrides.dig(:actor, :login) || "testuser",
        "url" => "https://api.github.com/users/testuser",
        "avatar_url" => "https://avatars.githubusercontent.com/u/1?",
        "gravatar_id" => ""
      },
      "repo" => {
        "id" => overrides.dig(:repo, :id) || rand(100_000),
        "name" => overrides.dig(:repo, :name) || "testuser/testrepo",
        "url" => "https://api.github.com/repos/testuser/testrepo"
      },
      "payload" => {
        "push_id" => overrides[:push_id] || rand(10**10),
        "ref" => overrides[:ref] || "refs/heads/main",
        "head" => overrides[:head] || SecureRandom.hex(20),
        "before" => overrides[:before] || SecureRandom.hex(20),
        "size" => 1,
        "distinct_size" => 1,
        "commits" => [
          {
            "sha" => SecureRandom.hex(20),
            "message" => "test commit",
            "author" => { "name" => "Test User", "email" => "test@example.com" }
          }
        ]
      },
      "public" => true,
      "created_at" => Time.current.iso8601
    }
  end

  def build_github_user(login: "testuser")
    {
      "login" => login,
      "id" => rand(100_000),
      "avatar_url" => "https://avatars.githubusercontent.com/u/1?",
      "url" => "https://api.github.com/users/#{login}",
      "type" => "User",
      "name" => "Test User",
      "company" => "Test Co",
      "blog" => "",
      "location" => "Earth",
      "public_repos" => 42,
      "followers" => 100,
      "following" => 50
    }
  end

  def build_github_repo(name: "testuser/testrepo")
    {
      "id" => rand(100_000),
      "name" => name.split("/").last,
      "full_name" => name,
      "description" => "A test repository",
      "language" => "Ruby",
      "stargazers_count" => 42,
      "forks_count" => 10,
      "watchers_count" => 42,
      "private" => false,
      "fork" => false,
      "url" => "https://api.github.com/repos/#{name}"
    }
  end

  private

  def rate_limit_headers
    {
      "x-ratelimit-limit" => "60",
      "x-ratelimit-remaining" => "55",
      "x-ratelimit-reset" => (Time.now.to_i + 3600).to_s
    }
  end
end

RSpec.configure do |config|
  config.include GithubApiHelpers
end
