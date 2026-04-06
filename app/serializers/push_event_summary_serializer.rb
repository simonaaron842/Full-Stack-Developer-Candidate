# frozen_string_literal: true

class PushEventSummarySerializer < Blueprinter::Base
  identifier :id

  fields :github_event_id, :ref

  field :branch do |event|
    event.branch_name
  end

  field :commit_count do |event|
    event.commit_count
  end

  field :github_created_at do |event|
    event.github_created_at&.iso8601
  end

  view :with_actor do
    field :actor_login do |event|
      event.actor.login
    end
  end
end
