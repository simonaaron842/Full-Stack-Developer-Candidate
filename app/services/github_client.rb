# frozen_string_literal: true

class GithubClient
  GITHUB_API_BASE = "https://api.github.com"
  USER_AGENT = "StrongMind-GitHub-Ingest/1.0"
  REQUEST_TIMEOUT = 15
  OPEN_TIMEOUT = 5
  MAX_RETRIES = 3

  class RateLimitExceeded < StandardError; end
  class ApiError < StandardError; end

  def initialize
    @rate_limit_state = RateLimitState.for("core")
    @logger = Rails.logger
  end

  def fetch_events(page: 1, per_page: 30)
    guard_rate_limit!

    response = connection.get("/events") do |req|
      req.params["per_page"] = per_page
      req.params["page"] = page
      req.headers["If-None-Match"] = @rate_limit_state.last_etag if page == 1 && @rate_limit_state.last_etag.present?
    end

    track_rate_limit!(response)

    case response.status
    when 200
      { events: Oj.safe_load(response.body), headers: response.headers, status: :ok }
    when 304
      @logger.info { "GitHub API returned 304 Not Modified — no new events" }
      { events: [], headers: response.headers, status: :not_modified }
    when 403
      handle_rate_limit_response(response)
    else
      raise ApiError, "GitHub API returned #{response.status}: #{response.body}"
    end
  end

  def fetch_resource(url)
    guard_rate_limit!

    response = connection.get(url)
    track_rate_limit!(response)

    case response.status
    when 200
      Oj.safe_load(response.body)
    when 403
      handle_rate_limit_response(response)
    when 404
      @logger.warn { "Resource not found: #{url}" }
      nil
    else
      raise ApiError, "GitHub API returned #{response.status} for #{url}"
    end
  end

  def fetch_binary(url)
    guard_rate_limit!

    response = binary_connection.get(url)

    case response.status
    when 200
      { body: response.body, content_type: response.headers["content-type"] }
    end
  end

  private

  def guard_rate_limit!
    @rate_limit_state.reload
    return if @rate_limit_state.safe_to_request?

    wait_time = @rate_limit_state.seconds_until_reset
    @logger.warn { "Rate limit approaching — #{@rate_limit_state.remaining} requests remaining, resets in #{wait_time}s" }
    raise RateLimitExceeded, "Rate limit will reset in #{wait_time} seconds"
  end

  def track_rate_limit!(response)
    @rate_limit_state.update_from_headers!(response.headers)
  rescue StandardError => e
    @logger.error { "Failed to update rate limit state: #{e.message}" }
  end

  def handle_rate_limit_response(response)
    reset_at = Time.at(response.headers["x-ratelimit-reset"].to_i)
    @logger.warn { "Rate limited by GitHub API — resets at #{reset_at}" }
    raise RateLimitExceeded, "Rate limited until #{reset_at}"
  end

  def connection
    @connection ||= build_connection(timeout: REQUEST_TIMEOUT, retries: MAX_RETRIES)
  end

  def binary_connection
    @binary_connection ||= build_connection(timeout: 30, open_timeout: 10, retries: 2, json: false)
  end

  def build_connection(timeout:, retries:, open_timeout: OPEN_TIMEOUT, json: true)
    Faraday.new(url: GITHUB_API_BASE) do |f|
      f.request :retry, max: retries, interval: 1, backoff_factor: 2,
                         exceptions: [Faraday::TimeoutError, Faraday::ConnectionFailed]
      f.headers["Accept"] = "application/vnd.github.v3+json" if json
      f.headers["User-Agent"] = USER_AGENT
      f.options.timeout = timeout
      f.options.open_timeout = open_timeout
      f.adapter Faraday.default_adapter
    end
  end
end
