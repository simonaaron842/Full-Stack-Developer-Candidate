require "rails_helper"

RSpec.describe RateLimitState do
  describe "validations" do
    subject { build(:rate_limit_state) }

    it { is_expected.to validate_presence_of(:resource) }
    it { is_expected.to validate_uniqueness_of(:resource) }
  end

  describe ".for" do
    it "returns existing state for a resource" do
      state = create(:rate_limit_state, resource: "core")
      expect(RateLimitState.for("core")).to eq(state)
    end

    it "creates a new state if one does not exist" do
      expect { RateLimitState.for("core") }.to change(RateLimitState, :count).by(1)
    end

    it "sets sensible defaults for new state" do
      state = RateLimitState.for("core")

      expect(state.limit_ceiling).to eq(60)
      expect(state.remaining).to eq(60)
      expect(state.server_poll_interval).to eq(60)
      expect(state.resets_at).to be_within(5.seconds).of(1.hour.from_now)
    end

    it "does not overwrite existing state" do
      create(:rate_limit_state, resource: "core", remaining: 10)
      state = RateLimitState.for("core")

      expect(state.remaining).to eq(10)
    end
  end

  describe "#safe_to_request?" do
    it "returns true when remaining is above threshold" do
      state = build(:rate_limit_state, remaining: 20)
      expect(state.safe_to_request?).to be true
    end

    it "returns false when remaining is at or below threshold" do
      state = build(:rate_limit_state, remaining: 3, resets_at: 1.hour.from_now)
      expect(state.safe_to_request?).to be false
    end

    it "returns false when remaining is exactly 5" do
      state = build(:rate_limit_state, remaining: 5, resets_at: 1.hour.from_now)
      expect(state.safe_to_request?).to be false
    end

    it "returns true when remaining is exactly 6" do
      state = build(:rate_limit_state, remaining: 6)
      expect(state.safe_to_request?).to be true
    end

    it "returns true when reset time has passed even if remaining is low" do
      state = build(:rate_limit_state, remaining: 0, resets_at: 1.hour.ago)
      expect(state.safe_to_request?).to be true
    end

    it "returns true when remaining is nil" do
      state = build(:rate_limit_state, remaining: nil)
      expect(state.safe_to_request?).to be true
    end

    it "returns false when remaining is 0 and reset is in the future" do
      state = build(:rate_limit_state, remaining: 0, resets_at: 30.minutes.from_now)
      expect(state.safe_to_request?).to be false
    end
  end

  describe "#seconds_until_reset" do
    it "returns seconds remaining until reset" do
      state = build(:rate_limit_state, resets_at: 30.minutes.from_now)
      expect(state.seconds_until_reset).to be_within(5).of(1800)
    end

    it "returns 0 when reset has already passed" do
      state = build(:rate_limit_state, resets_at: 1.hour.ago)
      expect(state.seconds_until_reset).to eq(0)
    end

    it "returns 0 when resets_at is nil" do
      state = build(:rate_limit_state, resets_at: nil)
      expect(state.seconds_until_reset).to eq(0)
    end
  end

  describe "#update_from_headers!" do
    it "updates state from GitHub API response headers" do
      state = create(:rate_limit_state)
      reset_time = (Time.now.to_i + 3600).to_s

      headers = {
        "x-ratelimit-limit" => "60",
        "x-ratelimit-remaining" => "42",
        "x-ratelimit-reset" => reset_time,
        "etag" => "W/\"abc123\"",
        "x-poll-interval" => "90"
      }

      state.update_from_headers!(headers)
      state.reload

      expect(state.limit_ceiling).to eq(60)
      expect(state.remaining).to eq(42)
      expect(state.last_etag).to eq("W/\"abc123\"")
      expect(state.server_poll_interval).to eq(90)
    end

    it "handles partial headers" do
      state = create(:rate_limit_state, remaining: 50)

      state.update_from_headers!({ "x-ratelimit-remaining" => "30" })
      state.reload

      expect(state.remaining).to eq(30)
      expect(state.limit_ceiling).to eq(60) # unchanged
    end

    it "does nothing with empty headers" do
      state = create(:rate_limit_state, remaining: 50)

      state.update_from_headers!({})
      expect(state.remaining).to eq(50)
    end
  end
end
