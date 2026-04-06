class CreateActors < ActiveRecord::Migration[7.1]
  def change
    create_table :actors do |t|
      t.bigint :github_id, null: false
      t.string :login, null: false
      t.string :display_login
      t.string :url
      t.string :avatar_url
      t.string :gravatar_id
      t.string :avatar_storage_key
      t.jsonb :raw_payload, default: {}
      t.datetime :last_enriched_at
      t.timestamps
    end

    add_index :actors, :github_id, unique: true
    add_index :actors, :login
    add_index :actors, :last_enriched_at
  end
end
