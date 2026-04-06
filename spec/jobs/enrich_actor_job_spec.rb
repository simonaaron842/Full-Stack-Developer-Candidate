require "rails_helper"

RSpec.describe EnrichActorJob do
  describe "#perform" do
    it "calls the actor enrichment service" do
      actor = create(:actor)
      service = instance_double(ActorEnrichmentService)
      allow(ActorEnrichmentService).to receive(:new).and_return(service)
      allow(service).to receive(:call)

      described_class.new.perform(actor.id)

      expect(service).to have_received(:call).with(actor)
    end

    it "does nothing when actor does not exist" do
      expect { described_class.new.perform(0) }.not_to raise_error
    end

    it "does nothing when actor_id is nil" do
      expect { described_class.new.perform(nil) }.not_to raise_error
    end
  end
end
