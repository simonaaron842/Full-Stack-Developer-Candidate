RateLimitState.find_or_create_by!(resource: "core") do |state|
  state.limit_ceiling = 60
  state.remaining = 60
  state.resets_at = 1.hour.from_now
  state.server_poll_interval = 60
end

Rails.logger.info "Seed data created successfully"
