require "rails_helper"

RSpec.describe Repository do
  describe "validations" do
    subject { build(:repository) }

    it { is_expected.to validate_presence_of(:github_id) }
    it { is_expected.to validate_uniqueness_of(:github_id) }
    it { is_expected.to validate_presence_of(:name) }
  end

  describe "associations" do
    it { is_expected.to have_many(:push_events) }
  end

  describe "#enriched?" do
    it "returns true when last_enriched_at is present" do
      repo = build(:repository, :enriched)
      expect(repo.enriched?).to be true
    end

    it "returns false when last_enriched_at is nil" do
      repo = build(:repository)
      expect(repo.enriched?).to be false
    end
  end

  describe "#stale?" do
    it "returns true when never enriched" do
      repo = build(:repository)
      expect(repo.stale?).to be true
    end

    it "returns true when enriched more than 24 hours ago" do
      repo = build(:repository, :stale)
      expect(repo.stale?).to be true
    end

    it "returns false when recently enriched" do
      repo = build(:repository, :enriched)
      expect(repo.stale?).to be false
    end

    it "returns false when enriched exactly at the 24-hour boundary" do
      repo = build(:repository, last_enriched_at: 23.hours.ago)
      expect(repo.stale?).to be false
    end
  end

  describe ".needing_enrichment" do
    it "includes repositories never enriched" do
      repo = create(:repository)
      expect(Repository.needing_enrichment).to include(repo)
    end

    it "includes stale repositories" do
      repo = create(:repository, :stale)
      expect(Repository.needing_enrichment).to include(repo)
    end

    it "excludes recently enriched repositories" do
      repo = create(:repository, :enriched)
      expect(Repository.needing_enrichment).not_to include(repo)
    end
  end

  describe ".by_language" do
    it "filters repositories by programming language" do
      ruby_repo = create(:repository, :enriched, language: "Ruby")
      create(:repository, :enriched, language: "Python")

      expect(Repository.by_language("Ruby")).to contain_exactly(ruby_repo)
    end

    it "returns empty when no match" do
      create(:repository, :enriched, language: "Ruby")

      expect(Repository.by_language("Haskell")).to be_empty
    end
  end

  describe ".most_active" do
    it "orders repositories by push event count descending" do
      popular_repo = create(:repository)
      quiet_repo = create(:repository)

      3.times { create(:push_event, repository: popular_repo) }
      1.times { create(:push_event, repository: quiet_repo) }

      expect(Repository.most_active.first).to eq(popular_repo)
    end
  end

  describe ".search_by_name" do
    it "finds repositories by partial name match" do
      repo = create(:repository, name: "rails/rails")
      create(:repository, name: "sinatra/sinatra")

      expect(Repository.search_by_name("rails")).to contain_exactly(repo)
    end

    it "finds repositories by full_name match" do
      repo = create(:repository, name: "my-repo", full_name: "org/my-repo")
      create(:repository, name: "other", full_name: "org/other")

      expect(Repository.search_by_name("my-repo")).to contain_exactly(repo)
    end

    it "is case-insensitive" do
      repo = create(:repository, name: "Rails")

      expect(Repository.search_by_name("rails")).to contain_exactly(repo)
    end

    it "escapes SQL wildcards in search input" do
      repo = create(:repository, name: "repo_with_percent%name")

      expect(Repository.search_by_name("percent%")).to contain_exactly(repo)
    end
  end

  describe "counter cache" do
    it "tracks push_events_count" do
      repo = create(:repository)
      expect(repo.push_events_count).to eq(0)

      create(:push_event, repository: repo)
      expect(repo.reload.push_events_count).to eq(1)
    end
  end
end
