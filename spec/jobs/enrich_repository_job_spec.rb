require "rails_helper"

RSpec.describe EnrichRepositoryJob do
  describe "#perform" do
    it "calls the repository enrichment service" do
      repo = create(:repository)
      service = instance_double(RepositoryEnrichmentService)
      allow(RepositoryEnrichmentService).to receive(:new).and_return(service)
      allow(service).to receive(:call)

      described_class.new.perform(repo.id)

      expect(service).to have_received(:call).with(repo)
    end

    it "does nothing when repository does not exist" do
      expect { described_class.new.perform(0) }.not_to raise_error
    end

    it "does nothing when repository_id is nil" do
      expect { described_class.new.perform(nil) }.not_to raise_error
    end
  end
end
