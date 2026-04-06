# frozen_string_literal: true

require "rails_helper"

RSpec.describe ActorSerializer do
  describe "default view" do
    it "returns base actor fields" do
      actor = create(:actor)

      result = described_class.render_as_hash(actor)

      expect(result).to include(:id, :github_id, :login, :avatar_url, :enriched, :push_event_count)
      expect(result).not_to include(:display_login, :url, :avatar_stored, :last_enriched_at)
    end

    it "returns correct push_event_count from counter cache" do
      actor = create(:actor)
      create_list(:push_event, 3, actor: actor)

      result = described_class.render_as_hash(actor.reload)

      expect(result[:push_event_count]).to eq(3)
    end

    it "serializes a collection" do
      create_list(:actor, 2)

      result = described_class.render_as_hash(Actor.all)

      expect(result).to be_an(Array)
      expect(result.size).to eq(2)
    end
  end

  describe ":detailed view" do
    it "includes detailed fields" do
      actor = create(:actor, :enriched)

      result = described_class.render_as_hash(actor, view: :detailed)

      expect(result).to include(:display_login, :url, :avatar_stored, :last_enriched_at)
    end

    it "formats last_enriched_at as iso8601" do
      actor = create(:actor, :enriched)

      result = described_class.render_as_hash(actor, view: :detailed)

      expect(result[:last_enriched_at]).to match(/\d{4}-\d{2}-\d{2}T/)
    end
  end

  describe ":compact view" do
    it "returns minimal fields for embedding" do
      actor = create(:actor)

      result = described_class.render_as_hash(actor, view: :compact)

      expect(result).to include(:id, :github_id, :login, :avatar_url)
      expect(result).not_to include(:enriched, :push_event_count)
    end
  end
end
