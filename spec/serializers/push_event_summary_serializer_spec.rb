# frozen_string_literal: true

require "rails_helper"

RSpec.describe PushEventSummarySerializer do
  describe "default view" do
    it "returns a compact event summary" do
      event = create(:push_event, ref: "refs/heads/main")

      result = described_class.render_as_hash(event)

      expect(result).to include(:id, :github_event_id, :ref, :branch, :commit_count, :github_created_at)
      expect(result[:branch]).to eq("main")
      expect(result).not_to include(:push_id, :head, :before, :actor, :repository)
    end
  end

  describe ":with_actor view" do
    it "includes actor_login" do
      event = create(:push_event)

      result = described_class.render_as_hash(event, view: :with_actor)

      expect(result[:actor_login]).to eq(event.actor.login)
    end
  end
end
