# frozen_string_literal: true

class ActorSerializer < Blueprinter::Base
  identifier :id

  fields :github_id, :login, :avatar_url

  field :enriched do |actor|
    actor.enriched?
  end

  field :push_event_count do |actor|
    actor.push_events_count
  end

  view :detailed do
    fields :display_login, :url

    field :avatar_stored do |actor|
      actor.avatar_stored?
    end

    field :last_enriched_at do |actor|
      actor.last_enriched_at&.iso8601
    end
  end

  view :compact do
    excludes :enriched, :push_event_count
  end
end
