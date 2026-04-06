# frozen_string_literal: true

class RateLimitState < ApplicationRecord
  SAFETY_THRESHOLD = 5
  DEFAULT_CEILING = 60
  DEFAULT_POLL_INTERVAL = 60

  validates :resource, presence: true, uniqueness: true

  def self.for(resource = "core")
    find_or_create_by!(resource: resource) do |state|
      state.limit_ceiling = DEFAULT_CEILING
      state.remaining = DEFAULT_CEILING
      state.resets_at = 1.hour.from_now
      state.server_poll_interval = DEFAULT_POLL_INTERVAL
    end
  end

  def safe_to_request?
    return true if remaining.nil? || remaining > SAFETY_THRESHOLD
    return true if resets_at.present? && resets_at <= Time.current

    false
  end

  def seconds_until_reset
    return 0 if resets_at.nil? || resets_at <= Time.current

    (resets_at - Time.current).ceil
  end

  def update_from_headers!(headers)
    attrs = extract_rate_limit_attrs(headers)
    update!(attrs) if attrs.present?
  end

  private

  def extract_rate_limit_attrs(headers)
    {}.tap do |attrs|
      attrs[:remaining] = headers["x-ratelimit-remaining"].to_i if headers["x-ratelimit-remaining"]
      attrs[:limit_ceiling] = headers["x-ratelimit-limit"].to_i if headers["x-ratelimit-limit"]
      attrs[:resets_at] = Time.at(headers["x-ratelimit-reset"].to_i) if headers["x-ratelimit-reset"]
      attrs[:last_etag] = headers["etag"] if headers["etag"]
      attrs[:server_poll_interval] = headers["x-poll-interval"].to_i if headers["x-poll-interval"]
    end
  end
end
