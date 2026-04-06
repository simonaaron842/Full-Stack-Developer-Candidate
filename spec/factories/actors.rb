FactoryBot.define do
  factory :actor do
    sequence(:github_id) { |n| 100_000 + n }
    sequence(:login) { |n| "developer_#{n}" }
    display_login { login }
    url { "https://api.github.com/users/#{login}" }
    avatar_url { "https://avatars.githubusercontent.com/u/#{github_id}?" }
    gravatar_id { "" }
    raw_payload { {} }

    trait :enriched do
      last_enriched_at { 1.hour.ago }
      raw_payload do
        {
          "login" => login,
          "id" => github_id,
          "type" => "User",
          "name" => "Developer #{github_id}",
          "public_repos" => rand(50)
        }
      end
    end

    trait :stale do
      last_enriched_at { 48.hours.ago }
    end

    trait :with_avatar do
      avatar_storage_key { "avatars/#{github_id}/abc12345" }
    end
  end
end
