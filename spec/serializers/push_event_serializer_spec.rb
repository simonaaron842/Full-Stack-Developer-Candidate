# frozen_string_literal: true

require "rails_helper"

RSpec.describe PushEventSerializer do
  describe "default view" do
    it "returns event fields with nested actor and repository" do
      event = create(:push_event)

      result = described_class.render_as_hash(event)

      expect(result).to include(
        :id, :github_event_id, :push_id, :ref, :branch, :head, :before,
        :size, :distinct_size, :commit_count, :enriched, :github_created_at
      )
      expect(result[:actor]).to include(:id, :github_id, :login)
      expect(result[:repository]).to include(:id, :github_id, :name)
      expect(result).not_to include(:raw_payload, :commits)
    end

    it "serializes a collection" do
      create_list(:push_event, 2)

      result = described_class.render_as_hash(PushEvent.includes(:actor, :repository).all)

      expect(result).to be_an(Array)
      expect(result.size).to eq(2)
    end
  end

  describe ":full view" do
    it "includes raw_payload and commits" do
      event = create(:push_event)

      result = described_class.render_as_hash(event, view: :full)

      expect(result).to include(:raw_payload, :commits)
      expect(result[:raw_payload]).to be_present
    end
  end
end
