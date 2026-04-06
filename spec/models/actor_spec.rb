require "rails_helper"

RSpec.describe Actor do
  describe "validations" do
    subject { build(:actor) }

    it { is_expected.to validate_presence_of(:github_id) }
    it { is_expected.to validate_uniqueness_of(:github_id) }
    it { is_expected.to validate_presence_of(:login) }
  end

  describe "associations" do
    it { is_expected.to have_many(:push_events) }
  end

  describe "#enriched?" do
    it "returns true when last_enriched_at is present" do
      actor = build(:actor, :enriched)
      expect(actor.enriched?).to be true
    end

    it "returns false when last_enriched_at is nil" do
      actor = build(:actor)
      expect(actor.enriched?).to be false
    end
  end

  describe "#stale?" do
    it "returns true when never enriched" do
      actor = build(:actor)
      expect(actor.stale?).to be true
    end

    it "returns true when enriched more than 24 hours ago" do
      actor = build(:actor, :stale)
      expect(actor.stale?).to be true
    end

    it "returns false when recently enriched" do
      actor = build(:actor, :enriched)
      expect(actor.stale?).to be false
    end

    it "returns false when enriched exactly at the 24-hour boundary" do
      actor = build(:actor, last_enriched_at: 23.hours.ago)
      expect(actor.stale?).to be false
    end
  end

  describe "#avatar_stored?" do
    it "returns true when avatar_storage_key is present" do
      actor = build(:actor, :with_avatar)
      expect(actor.avatar_stored?).to be true
    end

    it "returns false when avatar_storage_key is nil" do
      actor = build(:actor)
      expect(actor.avatar_stored?).to be false
    end

    it "returns false when avatar_storage_key is empty string" do
      actor = build(:actor, avatar_storage_key: "")
      expect(actor.avatar_stored?).to be false
    end
  end

  describe ".needing_enrichment" do
    it "includes actors never enriched" do
      actor = create(:actor)
      expect(Actor.needing_enrichment).to include(actor)
    end

    it "includes stale actors" do
      actor = create(:actor, :stale)
      expect(Actor.needing_enrichment).to include(actor)
    end

    it "excludes recently enriched actors" do
      actor = create(:actor, :enriched)
      expect(Actor.needing_enrichment).not_to include(actor)
    end
  end

  describe ".search_by_login" do
    it "finds actors by partial login match" do
      actor = create(:actor, login: "octocat")
      create(:actor, login: "other_user")

      expect(Actor.search_by_login("octo")).to contain_exactly(actor)
    end

    it "is case-insensitive" do
      actor = create(:actor, login: "OctoCat")

      expect(Actor.search_by_login("octocat")).to contain_exactly(actor)
    end

    it "returns empty when no match" do
      create(:actor, login: "octocat")

      expect(Actor.search_by_login("nonexistent")).to be_empty
    end

    it "escapes SQL wildcards in search input" do
      actor = create(:actor, login: "user_with_percent%name")

      expect(Actor.search_by_login("percent%")).to contain_exactly(actor)
    end
  end

  describe ".recently_active" do
    it "includes actors with recent push events" do
      actor = create(:actor)
      create(:push_event, actor: actor, created_at: 1.day.ago)

      expect(Actor.recently_active).to include(actor)
    end

    it "excludes actors with only old push events" do
      actor = create(:actor)
      create(:push_event, actor: actor, created_at: 8.days.ago)

      expect(Actor.recently_active).not_to include(actor)
    end
  end

  describe "counter cache" do
    it "tracks push_events_count" do
      actor = create(:actor)
      expect(actor.push_events_count).to eq(0)

      create(:push_event, actor: actor)
      expect(actor.reload.push_events_count).to eq(1)
    end
  end
end
