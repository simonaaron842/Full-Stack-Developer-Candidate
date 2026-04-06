# frozen_string_literal: true

class EnrichRepositoryJob < ApplicationJob
  sidekiq_options queue: :enrichment, retry: 3

  def perform(repository_id)
    repository = Repository.find_by(id: repository_id)
    return unless repository

    RepositoryEnrichmentService.new.call(repository)
  end
end
