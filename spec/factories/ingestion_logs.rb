FactoryBot.define do
  factory :ingestion_log do
    status { "started" }

    trait :completed do
      status { "completed" }
      events_fetched { 50 }
      events_persisted { 45 }
      events_skipped { 3 }
      events_failed { 2 }
      api_requests_made { 3 }
      duration_seconds { 2.5 }
    end

    trait :failed do
      status { "failed" }
      error_message { "Connection timeout" }
    end

    trait :rate_limited do
      status { "rate_limited" }
      rate_limit_remaining { 0 }
      rate_limit_reset_at { 1.hour.from_now }
    end
  end
end
