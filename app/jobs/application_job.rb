# frozen_string_literal: true

class ApplicationJob
  include Sidekiq::Job

  sidekiq_options retry: 3

  sidekiq_retries_exhausted do |job, exception|
    Rails.logger.error {
      "Job #{job['class']} (#{job['jid']}) exhausted all retries: #{exception.message}"
    }
  end
end
