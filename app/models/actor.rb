# frozen_string_literal: true

class Actor < ApplicationRecord
  include Enrichable

  has_many :push_events, dependent: :restrict_with_exception

  validates :github_id, presence: true, uniqueness: true
  validates :login, presence: true

  scope :recently_active, -> {
    joins(:push_events).where(push_events: { created_at: 7.days.ago.. }).distinct
  }
  scope :search_by_login, ->(query) {
    where(arel_table[:login].matches("%#{sanitize_sql_like(query)}%"))
  }

  def avatar_stored?
    avatar_storage_key.present?
  end
end
