class CreateRateLimitTracker < ActiveRecord::Migration[7.1]
  def change
    create_table :rate_limit_states do |t|
      t.string :resource, null: false, default: "core"
      t.integer :limit_ceiling
      t.integer :remaining
      t.datetime :resets_at
      t.string :last_etag
      t.integer :server_poll_interval, default: 60
      t.timestamps
    end

    add_index :rate_limit_states, :resource, unique: true
  end
end
