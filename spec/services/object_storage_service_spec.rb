# frozen_string_literal: true

require "rails_helper"

RSpec.describe ObjectStorageService do
  let(:s3_client) { instance_double(Aws::S3::Client) }
  let(:github_client) { instance_double(GithubClient) }
  let(:service) { described_class.new(s3_client: s3_client, github_client: github_client) }

  describe "#store_avatar" do
    let(:actor) { create(:actor, login: "octocat", avatar_url: "https://avatars.githubusercontent.com/u/1?") }

    it "downloads and stores avatar in S3" do
      allow(github_client).to receive(:fetch_binary)
        .and_return({ body: "png_data", content_type: "image/png" })
      allow(s3_client).to receive(:put_object)

      service.store_avatar(actor)

      expect(s3_client).to have_received(:put_object).with(
        hash_including(bucket: "github-ingest-avatars", content_type: "image/png")
      )
      expect(actor.reload.avatar_storage_key).to be_present
    end

    it "skips when avatar_url is blank" do
      actor.update_column(:avatar_url, nil)

      result = service.store_avatar(actor)

      expect(result).to be_nil
    end

    it "skips when avatar already stored" do
      actor.update_column(:avatar_storage_key, "avatars/123/existing")

      result = service.store_avatar(actor)

      expect(result).to be_nil
    end

    it "handles download failure gracefully" do
      allow(github_client).to receive(:fetch_binary).and_return(nil)

      result = service.store_avatar(actor)

      expect(result).to be_nil
      expect(actor.reload.avatar_storage_key).to be_nil
    end

    it "handles S3 errors gracefully" do
      allow(github_client).to receive(:fetch_binary)
        .and_return({ body: "png_data", content_type: "image/png" })
      allow(s3_client).to receive(:put_object)
        .and_raise(Aws::S3::Errors::ServiceError.new(nil, "S3 down"))

      result = service.store_avatar(actor)

      expect(result).to be_nil
      expect(actor.reload.avatar_storage_key).to be_nil
    end
  end

  describe "#store_raw_event" do
    let(:event) { create(:push_event, github_created_at: Time.zone.parse("2024-06-15 10:00:00")) }

    it "stores raw event JSON in S3" do
      allow(s3_client).to receive(:put_object)

      service.store_raw_event(event)

      expect(s3_client).to have_received(:put_object).with(
        hash_including(
          bucket: "github-ingest-raw-events",
          key: "events/2024/06/15/#{event.github_event_id}.json",
          content_type: "application/json"
        )
      )
      expect(event.reload.raw_payload_storage_key).to be_present
    end

    it "skips when already archived" do
      event.update_column(:raw_payload_storage_key, "events/existing.json")

      result = service.store_raw_event(event)

      expect(result).to be_nil
    end

    it "handles S3 errors gracefully" do
      allow(s3_client).to receive(:put_object)
        .and_raise(Aws::S3::Errors::ServiceError.new(nil, "S3 down"))

      result = service.store_raw_event(event)

      expect(result).to be_nil
      expect(event.reload.raw_payload_storage_key).to be_nil
    end
  end

  describe "#retrieve" do
    it "returns object body from S3" do
      body = StringIO.new("file contents")
      response = double("response", body: body)
      allow(s3_client).to receive(:get_object).and_return(response)

      result = service.retrieve("test-bucket", "test-key")

      expect(result).to eq("file contents")
    end

    it "returns nil when key does not exist" do
      allow(s3_client).to receive(:get_object)
        .and_raise(Aws::S3::Errors::NoSuchKey.new(nil, "not found"))

      result = service.retrieve("test-bucket", "missing-key")

      expect(result).to be_nil
    end
  end
end
