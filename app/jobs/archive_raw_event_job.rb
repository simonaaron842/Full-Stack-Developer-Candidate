# frozen_string_literal: true

class ArchiveRawEventJob < ApplicationJob
  sidekiq_options queue: :storage, retry: 2

  def perform(push_event_id)
    event = PushEvent.find_by(id: push_event_id)
    return unless event
    return if event.raw_payload_archived?

    ObjectStorageService.new.store_raw_event(event)
  end
end
