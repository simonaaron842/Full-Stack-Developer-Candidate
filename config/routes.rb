# frozen_string_literal: true

require "sidekiq/web"

Rails.application.routes.draw do
  mount Sidekiq::Web => "/sidekiq"

  namespace :api do
    namespace :v1 do
      resources :push_events, only: %i[index show]
      resources :actors, only: %i[index show]
      resources :repositories, only: %i[index show]

      get "health", to: "health#show"
      get "stats", to: "stats#show"
    end
  end

  root to: "api/v1/health#show"
end
