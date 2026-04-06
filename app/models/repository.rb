# frozen_string_literal: true

class Repository < ApplicationRecord
  include Enrichable

  has_many :push_events, dependent: :restrict_with_exception

  validates :github_id, presence: true, uniqueness: true
  validates :name, presence: true

  scope :by_language, ->(lang) { where(language: lang) }
  scope :most_active, -> { order(push_events_count: :desc) }
  scope :search_by_name, ->(query) {
    pattern = "%#{sanitize_sql_like(query)}%"
    where(arel_table[:name].matches(pattern).or(arel_table[:full_name].matches(pattern)))
  }
end
