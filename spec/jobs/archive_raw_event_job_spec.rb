require "rails_helper"

RSpec.describe ArchiveRawEventJob do
  describe "#perform" do
    it "calls object storage service to archive event" do
      event = create(:push_event)
      service = instance_double(ObjectStorageService)
      allow(ObjectStorageService).to receive(:new).and_return(service)
      allow(service).to receive(:store_raw_event)

      described_class.new.perform(event.id)

      expect(service).to have_received(:store_raw_event).with(event)
    end

    it "skips when event does not exist" do
      expect { described_class.new.perform(0) }.not_to raise_error
    end

    it "skips when event already archived" do
      event = create(:push_event, :archived)

      service = instance_double(ObjectStorageService)
      allow(ObjectStorageService).to receive(:new).and_return(service)
      allow(service).to receive(:store_raw_event)

      described_class.new.perform(event.id)

      expect(service).not_to have_received(:store_raw_event)
    end
  end
end
