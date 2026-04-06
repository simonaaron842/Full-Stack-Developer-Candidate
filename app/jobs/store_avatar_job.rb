# frozen_string_literal: true

class StoreAvatarJob < ApplicationJob
  sidekiq_options queue: :storage, retry: 2

  def perform(actor_id)
    actor = Actor.find_by(id: actor_id)
    return unless actor
    return if actor.avatar_stored?

    ObjectStorageService.new.store_avatar(actor)
  end
end
