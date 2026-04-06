FactoryBot.define do
  factory :push_event do
    sequence(:github_event_id) { |n| "#{30_000_000_000 + n}" }
    sequence(:push_id) { |n| 15_000_000_000 + n }
    association :actor
    association :repository
    ref { "refs/heads/main" }
    head { SecureRandom.hex(20) }
    add_attribute(:before) { SecureRandom.hex(20) }
    size { 1 }
    distinct_size { 1 }
    commits do
      [{
        "sha" => SecureRandom.hex(20),
        "message" => Faker::Lorem.sentence,
        "author" => { "name" => Faker::Name.name, "email" => Faker::Internet.email }
      }]
    end
    raw_payload do
      {
        "id" => github_event_id,
        "type" => "PushEvent",
        "actor" => { "id" => actor.github_id, "login" => actor.login },
        "repo" => { "id" => repository.github_id, "name" => repository.name },
        "payload" => { "push_id" => push_id, "ref" => ref, "head" => head, "before" => self.before }
      }
    end
    github_created_at { Time.current }

    trait :enriched do
      enriched { true }
    end

    trait :archived do
      raw_payload_storage_key { "events/#{Time.current.strftime('%Y/%m/%d')}/#{github_event_id}.json" }
    end
  end
end
