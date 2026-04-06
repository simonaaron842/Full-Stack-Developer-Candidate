# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V1::Health" do
  describe "GET /api/v1/health" do
    it "returns healthy status when all services are up" do
      allow_any_instance_of(Aws::S3::Client).to receive(:list_buckets).and_return(true)

      get "/api/v1/health"

      expect(response).to have_http_status(:ok)

      body = Oj.load(response.body)
      expect(body["status"]).to eq("healthy")
      expect(body["checks"]["database"]).to be true
      expect(body["checks"]["redis"]).to be true
      expect(body["checks"]["object_storage"]).to be true
    end

    it "includes version and timestamp" do
      allow_any_instance_of(Aws::S3::Client).to receive(:list_buckets).and_return(true)

      get "/api/v1/health"

      body = Oj.load(response.body)
      expect(body["version"]).to eq("1.0.0")
      expect(body["timestamp"]).to be_present
    end

    it "returns degraded when object storage is down" do
      allow_any_instance_of(Aws::S3::Client).to receive(:list_buckets)
        .and_raise(Aws::S3::Errors::ServiceError.new(nil, "Connection refused"))

      get "/api/v1/health"

      expect(response).to have_http_status(:service_unavailable)

      body = Oj.load(response.body)
      expect(body["status"]).to eq("degraded")
      expect(body["checks"]["object_storage"]).to be false
    end
  end

  describe "GET /" do
    it "root route serves the health check" do
      allow_any_instance_of(Aws::S3::Client).to receive(:list_buckets).and_return(true)

      get "/"

      expect(response).to have_http_status(:ok)

      body = Oj.load(response.body)
      expect(body["status"]).to eq("healthy")
    end
  end
end
