class CreatePushEvents < ActiveRecord::Migration[7.1]
  def change
    create_table :push_events do |t|
      t.string :github_event_id, null: false
      t.bigint :push_id, null: false
      t.references :actor, null: false, foreign_key: true
      t.references :repository, null: false, foreign_key: true
      t.string :ref, null: false
      t.string :head
      t.string :before
      t.integer :size, default: 0
      t.integer :distinct_size, default: 0
      t.jsonb :commits, default: []
      t.jsonb :raw_payload, null: false
      t.string :raw_payload_storage_key
      t.boolean :enriched, default: false, null: false
      t.datetime :github_created_at
      t.timestamps
    end

    add_index :push_events, :github_event_id, unique: true
    add_index :push_events, :push_id
    add_index :push_events, :ref
    add_index :push_events, :head
    add_index :push_events, :before
    add_index :push_events, :enriched
    add_index :push_events, :github_created_at
    add_index :push_events, [:repository_id, :github_created_at]
    add_index :push_events, [:actor_id, :github_created_at]
  end
end
