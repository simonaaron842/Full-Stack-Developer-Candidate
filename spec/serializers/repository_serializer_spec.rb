# frozen_string_literal: true

require "rails_helper"

RSpec.describe RepositorySerializer do
  describe "default view" do
    it "returns base repository fields" do
      repo = create(:repository)

      result = described_class.render_as_hash(repo)

      expect(result).to include(:id, :github_id, :name, :full_name, :language, :enriched, :push_event_count)
      expect(result).not_to include(:description, :stargazers_count, :forks_count)
    end

    it "returns correct push_event_count from counter cache" do
      repo = create(:repository)
      create_list(:push_event, 2, repository: repo)

      result = described_class.render_as_hash(repo.reload)

      expect(result[:push_event_count]).to eq(2)
    end

    it "serializes a collection" do
      create_list(:repository, 3)

      result = described_class.render_as_hash(Repository.all)

      expect(result).to be_an(Array)
      expect(result.size).to eq(3)
    end
  end

  describe ":detailed view" do
    it "includes detailed fields" do
      repo = create(:repository, :enriched)

      result = described_class.render_as_hash(repo, view: :detailed)

      expect(result).to include(:description, :stargazers_count, :forks_count, :watchers_count,
                                :private_repo, :fork, :last_enriched_at)
    end

    it "formats last_enriched_at as iso8601" do
      repo = create(:repository, :enriched)

      result = described_class.render_as_hash(repo, view: :detailed)

      expect(result[:last_enriched_at]).to match(/\d{4}-\d{2}-\d{2}T/)
    end
  end

  describe ":compact view" do
    it "returns minimal fields for embedding" do
      repo = create(:repository)

      result = described_class.render_as_hash(repo, view: :compact)

      expect(result).to include(:id, :github_id, :name, :full_name, :language)
      expect(result).not_to include(:enriched, :push_event_count)
    end
  end
end
