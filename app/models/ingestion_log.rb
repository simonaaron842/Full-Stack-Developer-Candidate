# frozen_string_literal: true

class IngestionLog < ApplicationRecord
  STATUSES = %w[started completed failed rate_limited].freeze

  validates :status, presence: true, inclusion: { in: STATUSES }

  scope :recent, -> { order(created_at: :desc) }
  scope :successful, -> { where(status: "completed") }
  scope :failed, -> { where(status: "failed") }

  def mark_completed!(attrs = {})
    update!(attrs.merge(status: "completed"))
  end

  def mark_failed!(error_message)
    update!(status: "failed", error_message: error_message)
  end

  def mark_rate_limited!(reset_at)
    update!(status: "rate_limited", rate_limit_reset_at: reset_at)
  end
end
