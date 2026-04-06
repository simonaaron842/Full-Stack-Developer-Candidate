require "rails_helper"

RSpec.describe ActorEnrichmentService do
  let(:client) { instance_double(GithubClient) }
  let(:service) { described_class.new(client: client) }

  describe "#call" do
    it "enriches an actor with data from the GitHub API" do
      actor = create(:actor, login: "octocat")
      enriched_data = build_github_user(login: "octocat")

      allow(client).to receive(:fetch_resource).and_return(enriched_data)

      service.call(actor)

      actor.reload
      expect(actor.last_enriched_at).to be_present
      expect(actor.raw_payload).to eq(enriched_data)
    end

    it "updates display_login and avatar_url from enrichment data" do
      actor = create(:actor, login: "octocat", display_login: nil, avatar_url: nil)
      enriched_data = build_github_user(login: "octocat")

      allow(client).to receive(:fetch_resource).and_return(enriched_data)

      service.call(actor)

      actor.reload
      expect(actor.display_login).to eq("octocat")
      expect(actor.avatar_url).to be_present
    end

    it "skips enrichment for recently enriched actors" do
      actor = create(:actor, :enriched)

      result = service.call(actor)

      expect(result).to be_nil
    end

    it "handles nil actor gracefully" do
      expect { service.call(nil) }.not_to raise_error
    end

    it "handles rate limiting without raising" do
      actor = create(:actor, login: "octocat")

      allow(client).to receive(:fetch_resource)
        .and_raise(GithubClient::RateLimitExceeded, "Rate limited")

      expect { service.call(actor) }.not_to raise_error
      expect(actor.reload.last_enriched_at).to be_nil
    end

    it "handles API returning nil data" do
      actor = create(:actor, login: "deleted_user")

      allow(client).to receive(:fetch_resource).and_return(nil)

      result = service.call(actor)
      expect(result).to be_nil
      expect(actor.reload.last_enriched_at).to be_nil
    end

    it "handles generic API errors without raising" do
      actor = create(:actor, login: "octocat")

      allow(client).to receive(:fetch_resource)
        .and_raise(GithubClient::ApiError, "502 Bad Gateway")

      expect { service.call(actor) }.not_to raise_error
      expect(actor.reload.last_enriched_at).to be_nil
    end

    it "enqueues avatar storage when avatar URL is present" do
      actor = create(:actor, login: "octocat", avatar_url: "https://avatars.githubusercontent.com/u/1?")
      enriched_data = build_github_user(login: "octocat")

      allow(client).to receive(:fetch_resource).and_return(enriched_data)

      service.call(actor)

      expect(StoreAvatarJob.jobs.size).to eq(1)
    end

    it "does not enqueue avatar storage when avatar already stored" do
      actor = create(:actor, :with_avatar, login: "octocat")
      enriched_data = build_github_user(login: "octocat")

      allow(client).to receive(:fetch_resource).and_return(enriched_data)

      service.call(actor)

      expect(StoreAvatarJob.jobs.size).to eq(0)
    end

    it "uses actor URL if available" do
      actor = create(:actor, login: "octocat", url: "https://api.github.com/users/octocat")

      allow(client).to receive(:fetch_resource)
        .with("https://api.github.com/users/octocat")
        .and_return(build_github_user(login: "octocat"))

      service.call(actor)

      expect(client).to have_received(:fetch_resource).with("https://api.github.com/users/octocat")
    end

    it "falls back to constructed URL when actor URL is nil" do
      actor = create(:actor, login: "octocat", url: nil)

      allow(client).to receive(:fetch_resource)
        .with("https://api.github.com/users/octocat")
        .and_return(build_github_user(login: "octocat"))

      service.call(actor)

      expect(client).to have_received(:fetch_resource).with("https://api.github.com/users/octocat")
    end

    it "returns the enriched actor on success" do
      actor = create(:actor, login: "octocat")
      enriched_data = build_github_user(login: "octocat")

      allow(client).to receive(:fetch_resource).and_return(enriched_data)

      result = service.call(actor)
      expect(result).to eq(actor)
    end
  end
end
