# frozen_string_literal: true

class EnrichActorJob < ApplicationJob
  sidekiq_options queue: :enrichment, retry: 3

  def perform(actor_id)
    actor = Actor.find_by(id: actor_id)
    return unless actor

    ActorEnrichmentService.new.call(actor)
  end
end
