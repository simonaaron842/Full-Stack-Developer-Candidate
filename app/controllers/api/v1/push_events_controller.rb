# frozen_string_literal: true

module Api
  module V1
    class PushEventsController < ApplicationController
      def index
        events = PushEvent.includes(:actor, :repository).recent
        events = apply_filters(events)
        events = paginate(events)

        render json: {
          data: PushEventSerializer.render_as_hash(events),
          meta: pagination_meta(events)
        }
      end

      def show
        event = PushEvent.includes(:actor, :repository).find(params[:id])

        render json: { data: PushEventSerializer.render_as_hash(event, view: :full) }
      end

      private

      def apply_filters(events)
        events = events.by_repository(params[:repository_id]) if params[:repository_id].present?
        events = events.by_actor(params[:actor_id]) if params[:actor_id].present?
        events = events.enriched if params[:enriched] == "true"
        events = events.since(parse_time(params[:since])) if params[:since].present?
        events
      end

      def parse_time(value)
        Time.iso8601(value)
      rescue ArgumentError
        Time.zone.parse(value)
      end
    end
  end
end
