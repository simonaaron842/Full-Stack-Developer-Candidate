# frozen_string_literal: true

class RepositoryEnrichmentService
  GITHUB_REPOS_URL = "https://api.github.com/repos"

  def initialize(client: GithubClient.new, logger: Rails.logger)
    @client = client
    @logger = logger
  end

  def call(repository)
    return if repository.nil?
    return unless repository.stale?

    url = repository.url.presence || "#{GITHUB_REPOS_URL}/#{repository.name}"
    enriched_data = @client.fetch_resource(url)

    unless enriched_data
      @logger.warn { "Could not enrich repository #{repository.name} — no data returned" }
      return
    end

    repository.update!(
      full_name: enriched_data["full_name"],
      description: enriched_data["description"],
      language: enriched_data["language"],
      stargazers_count: enriched_data["stargazers_count"].to_i,
      forks_count: enriched_data["forks_count"].to_i,
      watchers_count: enriched_data["watchers_count"].to_i,
      private_repo: enriched_data["private"] || false,
      fork: enriched_data["fork"] || false,
      raw_payload: enriched_data,
      last_enriched_at: Time.current
    )

    @logger.info { "Enriched repository #{repository.name} (#{repository.github_id})" }
    repository
  rescue GithubClient::RateLimitExceeded
    @logger.warn { "Skipping repository enrichment for #{repository.name} — rate limited" }
    nil
  rescue StandardError => e
    @logger.error { "Repository enrichment failed for #{repository.name}: #{e.message}" }
    nil
  end
end
