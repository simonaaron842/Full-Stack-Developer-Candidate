FactoryBot.define do
  factory :repository do
    sequence(:github_id) { |n| 200_000 + n }
    sequence(:name) { |n| "org_#{n}/repo_#{n}" }
    url { "https://api.github.com/repos/#{name}" }
    raw_payload { {} }

    trait :enriched do
      full_name { name }
      description { "A sample repository" }
      language { %w[Ruby Python JavaScript Go Rust].sample }
      stargazers_count { rand(1000) }
      forks_count { rand(100) }
      watchers_count { rand(500) }
      last_enriched_at { 1.hour.ago }
    end

    trait :stale do
      last_enriched_at { 48.hours.ago }
    end
  end
end
