# frozen_string_literal: true

module Api
  module V1
    class ActorsController < ApplicationController
      def index
        actors = Actor.order(updated_at: :desc)
        actors = actors.search_by_login(params[:search]) if params[:search].present?
        actors = paginate(actors)

        render json: {
          data: ActorSerializer.render_as_hash(actors),
          meta: pagination_meta(actors)
        }
      end

      def show
        actor = Actor.find(params[:id])
        recent_events = actor.push_events.recent.limit(10)

        render json: {
          data: ActorSerializer.render_as_hash(actor, view: :detailed),
          recent_push_events: PushEventSummarySerializer.render_as_hash(recent_events)
        }
      end
    end
  end
end
