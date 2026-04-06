# frozen_string_literal: true

source "https://rubygems.org"

ruby "3.2.2"

gem "rails", "~> 7.1.2"
gem "pg", "~> 1.5"
gem "puma", "~> 6.4"
gem "bootsnap", require: false

# HTTP & background processing
gem "faraday", "~> 2.7"
gem "faraday-retry", "~> 2.2"
gem "sidekiq", "~> 7.2"
gem "sidekiq-scheduler", "~> 5.0"
gem "redis", "~> 5.0"

# Storage & serialization
gem "aws-sdk-s3", "~> 1.141"
gem "oj", "~> 3.16"

# API utilities
gem "blueprinter", "~> 1.0"
gem "lograge", "~> 0.14"
gem "rack-cors", "~> 2.0"
gem "kaminari", "~> 1.2"

group :development, :test do
  gem "rspec-rails", "~> 6.1"
  gem "factory_bot_rails", "~> 6.4"
  gem "faker", "~> 3.2"
  gem "webmock", "~> 3.19"
  gem "shoulda-matchers", "~> 5.3"
  gem "database_cleaner-active_record", "~> 2.1"
  gem "simplecov", "~> 0.22", require: false
  gem "timecop", "~> 0.9"
end
