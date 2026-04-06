# frozen_string_literal: true

class RepositorySerializer < Blueprinter::Base
  identifier :id

  fields :github_id, :name, :full_name, :language

  field :enriched do |repo|
    repo.enriched?
  end

  field :push_event_count do |repo|
    repo.push_events_count
  end

  view :detailed do
    fields :description, :stargazers_count, :forks_count, :watchers_count, :private_repo, :fork

    field :last_enriched_at do |repo|
      repo.last_enriched_at&.iso8601
    end
  end

  view :compact do
    excludes :enriched, :push_event_count
  end
end
