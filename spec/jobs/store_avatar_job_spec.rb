require "rails_helper"

RSpec.describe StoreAvatarJob do
  describe "#perform" do
    it "calls object storage service to store avatar" do
      actor = create(:actor)
      service = instance_double(ObjectStorageService)
      allow(ObjectStorageService).to receive(:new).and_return(service)
      allow(service).to receive(:store_avatar)

      described_class.new.perform(actor.id)

      expect(service).to have_received(:store_avatar).with(actor)
    end

    it "skips when actor does not exist" do
      expect { described_class.new.perform(0) }.not_to raise_error
    end

    it "skips when avatar already stored" do
      actor = create(:actor, :with_avatar)

      service = instance_double(ObjectStorageService)
      allow(ObjectStorageService).to receive(:new).and_return(service)
      allow(service).to receive(:store_avatar)

      described_class.new.perform(actor.id)

      expect(service).not_to have_received(:store_avatar)
    end
  end
end
