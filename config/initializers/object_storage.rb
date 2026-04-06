# frozen_string_literal: true

require "aws-sdk-s3"

Aws.config.update(
  endpoint: ENV.fetch("MINIO_ENDPOINT", "http://minio:9000"),
  access_key_id: ENV.fetch("MINIO_ACCESS_KEY", "minioadmin"),
  secret_access_key: ENV.fetch("MINIO_SECRET_KEY", "minioadmin"),
  force_path_style: true,
  region: "us-east-1"
)
