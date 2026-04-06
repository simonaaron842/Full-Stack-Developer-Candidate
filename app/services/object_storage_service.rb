# frozen_string_literal: true

class ObjectStorageService
  def initialize(s3_client: Aws::S3::Client.new, github_client: GithubClient.new)
    @s3 = s3_client
    @github_client = github_client
  end

  def store_avatar(actor)
    return if actor.avatar_url.blank?
    return if actor.avatar_stored?

    result = @github_client.fetch_binary(actor.avatar_url)
    return unless result

    key = "avatars/#{actor.github_id}/#{Digest::SHA256.hexdigest(actor.avatar_url)[0..7]}"
    bucket = ENV.fetch("MINIO_BUCKET_AVATARS", "github-ingest-avatars")

    @s3.put_object(bucket: bucket, key: key, body: result[:body], content_type: result[:content_type] || "image/png")
    actor.update!(avatar_storage_key: key)

    Rails.logger.info { "Stored avatar for #{actor.login} at #{key}" }
    key
  rescue StandardError => e
    Rails.logger.error { "Avatar storage failed for #{actor.login}: #{e.message}" }
    nil
  end

  def store_raw_event(push_event)
    return if push_event.raw_payload_archived?

    key = "events/#{push_event.github_created_at&.strftime('%Y/%m/%d')}/#{push_event.github_event_id}.json"
    bucket = ENV.fetch("MINIO_BUCKET_RAW_EVENTS", "github-ingest-raw-events")

    @s3.put_object(bucket: bucket, key: key, body: Oj.dump(push_event.raw_payload), content_type: "application/json")
    push_event.update!(raw_payload_storage_key: key)

    Rails.logger.info { "Archived raw event #{push_event.github_event_id} at #{key}" }
    key
  rescue StandardError => e
    Rails.logger.error { "Raw event storage failed for #{push_event.github_event_id}: #{e.message}" }
    nil
  end

  def retrieve(bucket, key)
    response = @s3.get_object(bucket: bucket, key: key)
    response.body.read
  rescue Aws::S3::Errors::NoSuchKey
    nil
  end
end
