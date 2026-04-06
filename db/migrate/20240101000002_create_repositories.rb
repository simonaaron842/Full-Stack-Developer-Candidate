class CreateRepositories < ActiveRecord::Migration[7.1]
  def change
    create_table :repositories do |t|
      t.bigint :github_id, null: false
      t.string :name, null: false
      t.string :full_name
      t.string :url
      t.string :description
      t.string :language
      t.integer :stargazers_count, default: 0
      t.integer :forks_count, default: 0
      t.integer :watchers_count, default: 0
      t.boolean :private_repo, default: false
      t.boolean :fork, default: false
      t.jsonb :raw_payload, default: {}
      t.datetime :last_enriched_at
      t.timestamps
    end

    add_index :repositories, :github_id, unique: true
    add_index :repositories, :name
    add_index :repositories, :full_name
    add_index :repositories, :language
    add_index :repositories, :last_enriched_at
  end
end
