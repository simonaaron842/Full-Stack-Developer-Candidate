# frozen_string_literal: true

class PushEventSerializer < Blueprinter::Base
  identifier :id

  fields :github_event_id, :push_id, :ref, :head, :before,
         :size, :distinct_size, :enriched

  field :branch do |event|
    event.branch_name
  end

  field :commit_count do |event|
    event.commit_count
  end

  field :github_created_at do |event|
    event.github_created_at&.iso8601
  end

  association :actor, blueprint: ActorSerializer, view: :compact
  association :repository, blueprint: RepositorySerializer, view: :compact

  view :full do
    field :raw_payload
    field :commits
  end
end
