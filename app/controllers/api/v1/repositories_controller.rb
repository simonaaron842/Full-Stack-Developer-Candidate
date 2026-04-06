# frozen_string_literal: true

module Api
  module V1
    class RepositoriesController < ApplicationController
      def index
        repositories = Repository.order(updated_at: :desc)
        repositories = repositories.by_language(params[:language]) if params[:language].present?
        repositories = repositories.search_by_name(params[:search]) if params[:search].present?
        repositories = paginate(repositories)

        render json: {
          data: RepositorySerializer.render_as_hash(repositories),
          meta: pagination_meta(repositories)
        }
      end

      def show
        repository = Repository.find(params[:id])
        recent_events = repository.push_events.includes(:actor).recent.limit(10)

        render json: {
          data: RepositorySerializer.render_as_hash(repository, view: :detailed),
          recent_push_events: PushEventSummarySerializer.render_as_hash(recent_events, view: :with_actor)
        }
      end
    end
  end
end
