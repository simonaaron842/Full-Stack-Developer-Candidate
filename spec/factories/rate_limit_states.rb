FactoryBot.define do
  factory :rate_limit_state do
    resource { "core" }
    limit_ceiling { 60 }
    remaining { 55 }
    resets_at { 1.hour.from_now }
    server_poll_interval { 60 }

    trait :exhausted do
      remaining { 0 }
      resets_at { 30.minutes.from_now }
    end

    trait :near_limit do
      remaining { 3 }
      resets_at { 10.minutes.from_now }
    end
  end
end
