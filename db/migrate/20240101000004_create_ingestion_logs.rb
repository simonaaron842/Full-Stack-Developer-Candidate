class CreateIngestionLogs < ActiveRecord::Migration[7.1]
  def change
    create_table :ingestion_logs do |t|
      t.string :status, null: false, default: "started"
      t.integer :events_fetched, default: 0
      t.integer :events_persisted, default: 0
      t.integer :events_skipped, default: 0
      t.integer :events_failed, default: 0
      t.integer :api_requests_made, default: 0
      t.integer :rate_limit_remaining
      t.datetime :rate_limit_reset_at
      t.string :etag
      t.integer :poll_interval
      t.text :error_message
      t.float :duration_seconds
      t.timestamps
    end

    add_index :ingestion_logs, :status
    add_index :ingestion_logs, :created_at
  end
end
