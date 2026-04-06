# frozen_string_literal: true

class PushEvent < ApplicationRecord
  belongs_to :actor, counter_cache: true
  belongs_to :repository, counter_cache: true

  validates :github_event_id, presence: true, uniqueness: true
  validates :push_id, presence: true
  validates :ref, presence: true
  validates :raw_payload, presence: true

  scope :enriched, -> { where(enriched: true) }
  scope :pending_enrichment, -> { where(enriched: false) }
  scope :recent, -> { order(github_created_at: :desc) }
  scope :by_repository, ->(repo_id) { where(repository_id: repo_id) }
  scope :by_actor, ->(actor_id) { where(actor_id: actor_id) }
  scope :created_between, ->(start_date, end_date) { where(github_created_at: start_date..end_date) }
  scope :since, ->(time) { where(github_created_at: time..) }

  def branch_name
    ref&.delete_prefix("refs/heads/")
  end

  def commit_count
    commits&.size || 0
  end

  def raw_payload_archived?
    raw_payload_storage_key.present?
  end
end
