# frozen_string_literal: true

module Api
  module V1
    class HealthController < ApplicationController
      def show
        checks = {
          database: database_connected?,
          redis: redis_connected?,
          object_storage: object_storage_connected?
        }

        status = checks.values.all? ? :ok : :service_unavailable

        render json: {
          status: status == :ok ? "healthy" : "degraded",
          version: "1.0.0",
          timestamp: Time.current.iso8601,
          checks: checks
        }, status: status
      end

      private

      def database_connected?
        ActiveRecord::Base.connection.active?
      rescue StandardError
        false
      end

      def redis_connected?
        Sidekiq.redis { |conn| conn.ping == "PONG" }
      rescue StandardError
        false
      end

      def object_storage_connected?
        Aws::S3::Client.new.list_buckets
        true
      rescue StandardError
        false
      end
    end
  end
end
