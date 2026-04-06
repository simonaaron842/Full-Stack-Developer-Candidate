# frozen_string_literal: true

module Enrichable
  extend ActiveSupport::Concern

  ENRICHMENT_TTL = 24.hours

  included do
    scope :needing_enrichment, -> {
      where(last_enriched_at: nil).or(where(last_enriched_at: ...ENRICHMENT_TTL.ago))
    }
  end

  def enriched?
    last_enriched_at.present?
  end

  def stale?
    last_enriched_at.nil? || last_enriched_at < ENRICHMENT_TTL.ago
  end
end
