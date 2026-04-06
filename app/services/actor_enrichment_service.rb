# frozen_string_literal: true

class ActorEnrichmentService
  GITHUB_USERS_URL = "https://api.github.com/users"

  def initialize(client: GithubClient.new, logger: Rails.logger)
    @client = client
    @logger = logger
  end

  def call(actor)
    return if actor.nil?
    return unless actor.stale?

    url = actor.url.presence || "#{GITHUB_USERS_URL}/#{actor.login}"
    enriched_data = @client.fetch_resource(url)

    unless enriched_data
      @logger.warn { "Could not enrich actor #{actor.login} — no data returned" }
      return
    end

    actor.update!(
      display_login: enriched_data["login"],
      avatar_url: enriched_data["avatar_url"],
      url: enriched_data["url"],
      raw_payload: enriched_data,
      last_enriched_at: Time.current
    )

    StoreAvatarJob.perform_async(actor.id) if actor.avatar_url.present? && !actor.avatar_stored?

    @logger.info { "Enriched actor #{actor.login} (#{actor.github_id})" }
    actor
  rescue GithubClient::RateLimitExceeded
    @logger.warn { "Skipping actor enrichment for #{actor.login} — rate limited" }
    nil
  rescue StandardError => e
    @logger.error { "Actor enrichment failed for #{actor.login}: #{e.message}" }
    nil
  end
end
