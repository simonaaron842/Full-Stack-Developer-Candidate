# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.1].define(version: 2024_01_01_000007) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "actors", force: :cascade do |t|
    t.bigint "github_id", null: false
    t.string "login", null: false
    t.string "display_login"
    t.string "url"
    t.string "avatar_url"
    t.string "gravatar_id"
    t.string "avatar_storage_key"
    t.jsonb "raw_payload", default: {}
    t.datetime "last_enriched_at"
    t.integer "push_events_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["github_id"], name: "index_actors_on_github_id", unique: true
    t.index ["last_enriched_at"], name: "index_actors_on_last_enriched_at"
    t.index ["login"], name: "index_actors_on_login"
  end

  create_table "ingestion_logs", force: :cascade do |t|
    t.string "status", default: "started", null: false
    t.integer "events_fetched", default: 0
    t.integer "events_persisted", default: 0
    t.integer "events_skipped", default: 0
    t.integer "events_failed", default: 0
    t.integer "api_requests_made", default: 0
    t.integer "rate_limit_remaining"
    t.datetime "rate_limit_reset_at"
    t.string "etag"
    t.integer "poll_interval"
    t.text "error_message"
    t.float "duration_seconds"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_ingestion_logs_on_created_at"
    t.index ["status"], name: "index_ingestion_logs_on_status"
  end

  create_table "push_events", force: :cascade do |t|
    t.string "github_event_id", null: false
    t.bigint "push_id", null: false
    t.bigint "actor_id", null: false
    t.bigint "repository_id", null: false
    t.string "ref", null: false
    t.string "head"
    t.string "before"
    t.integer "size", default: 0
    t.integer "distinct_size", default: 0
    t.jsonb "commits", default: []
    t.jsonb "raw_payload", null: false
    t.string "raw_payload_storage_key"
    t.boolean "enriched", default: false, null: false
    t.datetime "github_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["actor_id", "github_created_at"], name: "index_push_events_on_actor_id_and_github_created_at"
    t.index ["actor_id"], name: "index_push_events_on_actor_id"
    t.index ["before"], name: "index_push_events_on_before"
    t.index ["enriched"], name: "index_push_events_on_enriched"
    t.index ["github_created_at"], name: "index_push_events_on_github_created_at"
    t.index ["github_event_id"], name: "index_push_events_on_github_event_id", unique: true
    t.index ["head"], name: "index_push_events_on_head"
    t.index ["push_id"], name: "index_push_events_on_push_id"
    t.index ["ref"], name: "index_push_events_on_ref"
    t.index ["repository_id", "github_created_at"], name: "index_push_events_on_repository_id_and_github_created_at"
    t.index ["repository_id"], name: "index_push_events_on_repository_id"
  end

  create_table "rate_limit_states", force: :cascade do |t|
    t.string "resource", default: "core", null: false
    t.integer "limit_ceiling"
    t.integer "remaining"
    t.datetime "resets_at"
    t.string "last_etag"
    t.integer "server_poll_interval", default: 60
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["resource"], name: "index_rate_limit_states_on_resource", unique: true
  end

  create_table "repositories", force: :cascade do |t|
    t.bigint "github_id", null: false
    t.string "name", null: false
    t.string "full_name"
    t.string "url"
    t.text "description"
    t.string "language"
    t.integer "stargazers_count", default: 0
    t.integer "forks_count", default: 0
    t.integer "watchers_count", default: 0
    t.boolean "private_repo", default: false
    t.boolean "fork", default: false
    t.jsonb "raw_payload", default: {}
    t.datetime "last_enriched_at"
    t.integer "push_events_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["full_name"], name: "index_repositories_on_full_name"
    t.index ["github_id"], name: "index_repositories_on_github_id", unique: true
    t.index ["language"], name: "index_repositories_on_language"
    t.index ["last_enriched_at"], name: "index_repositories_on_last_enriched_at"
    t.index ["name"], name: "index_repositories_on_name"
  end

  add_foreign_key "push_events", "actors"
  add_foreign_key "push_events", "repositories"
end
