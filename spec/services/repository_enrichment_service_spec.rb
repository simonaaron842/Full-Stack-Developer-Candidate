require "rails_helper"

RSpec.describe RepositoryEnrichmentService do
  let(:client) { instance_double(GithubClient) }
  let(:service) { described_class.new(client: client) }

  describe "#call" do
    it "enriches a repository with data from the GitHub API" do
      repo = create(:repository, name: "octocat/hello-world")
      enriched_data = build_github_repo(name: "octocat/hello-world")

      allow(client).to receive(:fetch_resource).and_return(enriched_data)

      service.call(repo)

      repo.reload
      expect(repo.last_enriched_at).to be_present
      expect(repo.language).to eq("Ruby")
      expect(repo.full_name).to eq("octocat/hello-world")
    end

    it "persists all metadata fields" do
      repo = create(:repository, name: "popular/project")
      enriched_data = build_github_repo(name: "popular/project").merge(
        "stargazers_count" => 5000,
        "forks_count" => 800,
        "watchers_count" => 3000,
        "private" => false,
        "fork" => true,
        "description" => "A popular project"
      )

      allow(client).to receive(:fetch_resource).and_return(enriched_data)

      service.call(repo)

      repo.reload
      expect(repo.stargazers_count).to eq(5000)
      expect(repo.forks_count).to eq(800)
      expect(repo.watchers_count).to eq(3000)
      expect(repo.private_repo).to be false
      expect(repo.fork).to be true
      expect(repo.description).to eq("A popular project")
    end

    it "stores raw payload from API" do
      repo = create(:repository, name: "org/repo")
      enriched_data = build_github_repo(name: "org/repo")

      allow(client).to receive(:fetch_resource).and_return(enriched_data)

      service.call(repo)

      repo.reload
      expect(repo.raw_payload).to eq(enriched_data)
    end

    it "skips enrichment for recently enriched repositories" do
      repo = create(:repository, :enriched)

      result = service.call(repo)

      expect(result).to be_nil
    end

    it "handles nil repository gracefully" do
      expect { service.call(nil) }.not_to raise_error
    end

    it "handles API errors without raising" do
      repo = create(:repository, name: "org/deleted-repo")

      allow(client).to receive(:fetch_resource).and_return(nil)

      expect { service.call(repo) }.not_to raise_error
      expect(repo.reload.last_enriched_at).to be_nil
    end

    it "handles rate limiting without raising" do
      repo = create(:repository, name: "org/repo")

      allow(client).to receive(:fetch_resource)
        .and_raise(GithubClient::RateLimitExceeded, "Rate limited")

      expect { service.call(repo) }.not_to raise_error
      expect(repo.reload.last_enriched_at).to be_nil
    end

    it "handles generic errors without raising" do
      repo = create(:repository, name: "org/repo")

      allow(client).to receive(:fetch_resource)
        .and_raise(GithubClient::ApiError, "Server error")

      expect { service.call(repo) }.not_to raise_error
    end

    it "uses repository URL if available" do
      repo = create(:repository, name: "org/repo", url: "https://api.github.com/repos/org/repo")

      allow(client).to receive(:fetch_resource)
        .with("https://api.github.com/repos/org/repo")
        .and_return(build_github_repo(name: "org/repo"))

      service.call(repo)

      expect(client).to have_received(:fetch_resource).with("https://api.github.com/repos/org/repo")
    end

    it "falls back to constructed URL when repository URL is nil" do
      repo = create(:repository, name: "org/repo", url: nil)

      allow(client).to receive(:fetch_resource)
        .with("https://api.github.com/repos/org/repo")
        .and_return(build_github_repo(name: "org/repo"))

      service.call(repo)

      expect(client).to have_received(:fetch_resource).with("https://api.github.com/repos/org/repo")
    end

    it "returns the enriched repository on success" do
      repo = create(:repository, name: "org/repo")
      enriched_data = build_github_repo(name: "org/repo")

      allow(client).to receive(:fetch_resource).and_return(enriched_data)

      result = service.call(repo)
      expect(result).to eq(repo)
    end
  end
end
