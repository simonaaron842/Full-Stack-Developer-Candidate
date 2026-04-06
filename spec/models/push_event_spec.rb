require "rails_helper"

RSpec.describe PushEvent do
  describe "validations" do
    subject { create(:push_event, github_event_id: "evt_abc123") }

    it { is_expected.to validate_presence_of(:github_event_id) }
    it { is_expected.to validate_uniqueness_of(:github_event_id) }
    it { is_expected.to validate_presence_of(:push_id) }
    it { is_expected.to validate_presence_of(:ref) }
    it { is_expected.to validate_presence_of(:raw_payload) }
  end

  describe "associations" do
    it { is_expected.to belong_to(:actor).counter_cache(true) }
    it { is_expected.to belong_to(:repository).counter_cache(true) }
  end

  describe "#branch_name" do
    it "strips refs/heads/ prefix from ref" do
      event = build(:push_event, ref: "refs/heads/feature/new-thing")
      expect(event.branch_name).to eq("feature/new-thing")
    end

    it "strips only the first occurrence of refs/heads/" do
      event = build(:push_event, ref: "refs/heads/refs/heads/nested")
      expect(event.branch_name).to eq("refs/heads/nested")
    end

    it "returns ref unchanged when no refs/heads/ prefix" do
      event = build(:push_event, ref: "refs/tags/v1.0")
      expect(event.branch_name).to eq("refs/tags/v1.0")
    end

    it "returns nil when ref is nil" do
      event = build(:push_event)
      event.ref = nil
      expect(event.branch_name).to be_nil
    end
  end

  describe "#commit_count" do
    it "returns the number of commits" do
      event = build(:push_event, commits: [{ "sha" => "abc" }, { "sha" => "def" }])
      expect(event.commit_count).to eq(2)
    end

    it "returns 0 when commits is nil" do
      event = build(:push_event, commits: nil)
      expect(event.commit_count).to eq(0)
    end

    it "returns 0 when commits is empty" do
      event = build(:push_event, commits: [])
      expect(event.commit_count).to eq(0)
    end
  end

  describe "#raw_payload_archived?" do
    it "returns true when raw_payload_storage_key is present" do
      event = build(:push_event, :archived)
      expect(event.raw_payload_archived?).to be true
    end

    it "returns false when raw_payload_storage_key is nil" do
      event = build(:push_event)
      expect(event.raw_payload_archived?).to be false
    end
  end

  describe "scopes" do
    let!(:enriched_event) { create(:push_event, :enriched) }
    let!(:pending_event) { create(:push_event) }

    it ".enriched returns only enriched events" do
      expect(PushEvent.enriched).to contain_exactly(enriched_event)
    end

    it ".pending_enrichment returns non-enriched events" do
      expect(PushEvent.pending_enrichment).to contain_exactly(pending_event)
    end

    it ".recent orders by github_created_at descending" do
      _old_event = create(:push_event, github_created_at: 1.year.ago)
      new_event = create(:push_event, github_created_at: 1.year.from_now)

      expect(PushEvent.recent.first).to eq(new_event)
    end

    it ".by_repository filters by repository_id" do
      repo = enriched_event.repository
      expect(PushEvent.by_repository(repo.id)).to contain_exactly(enriched_event)
    end

    it ".by_actor filters by actor_id" do
      actor = pending_event.actor
      expect(PushEvent.by_actor(actor.id)).to contain_exactly(pending_event)
    end

    it ".created_between filters by date range" do
      old_event = create(:push_event, github_created_at: 5.days.ago)
      recent_event = create(:push_event, github_created_at: 1.day.ago)

      results = PushEvent.created_between(2.days.ago, Time.current)
      expect(results).to include(recent_event)
      expect(results).not_to include(old_event)
    end
  end

  describe "uniqueness" do
    it "prevents duplicate github_event_ids" do
      create(:push_event, github_event_id: "12345")

      duplicate = build(:push_event, github_event_id: "12345")
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:github_event_id]).to include("has already been taken")
    end
  end
end
