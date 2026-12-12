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

ActiveRecord::Schema[8.1].define(version: 2026_12_12_153726) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pgcrypto"

  create_table "accounts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.float "balance", default: 0.0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "space_id", null: false
    t.uuid "user_id"
    t.datetime "archived_at"
    t.boolean "set_aside", default: false, null: false
    t.index "lower((name)::text), space_id", name: "index_accounts_on_lower_name_and_space_id", unique: true
    t.index ["archived_at"], name: "index_accounts_on_archived_at"
    t.index ["space_id"], name: "index_accounts_on_space_id"
    t.index ["user_id"], name: "index_accounts_on_user_id"
  end

  create_table "activation_milestones", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.index ["user_id", "name"], name: "index_activation_milestones_on_user_id_and_name", unique: true
    t.index ["user_id"], name: "index_activation_milestones_on_user_id"
  end

  create_table "active_storage_attachments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.uuid "record_id", null: false
    t.uuid "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "activity_events", id: :uuid, default: nil, force: :cascade do |t|
    t.uuid "user_id"
    t.uuid "space_id"
    t.string "name", null: false
    t.jsonb "properties", default: {}, null: false
    t.string "platform"
    t.string "origin", default: "live", null: false
    t.datetime "occurred_at", null: false
    t.datetime "created_at", null: false
    t.index ["name", "occurred_at"], name: "index_activity_events_on_name_and_occurred_at"
    t.index ["occurred_at"], name: "index_activity_events_on_occurred_at"
    t.index ["user_id", "occurred_at"], name: "index_activity_events_on_user_id_and_occurred_at"
  end

  create_table "admin_audit_logs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "admin_user_id", null: false
    t.string "action", null: false
    t.string "target_type"
    t.uuid "target_id"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["action"], name: "index_admin_audit_logs_on_action"
    t.index ["admin_user_id"], name: "index_admin_audit_logs_on_admin_user_id"
    t.index ["target_type", "target_id"], name: "index_admin_audit_logs_on_target_type_and_target_id"
  end

  create_table "budget_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "space_id", null: false
    t.uuid "budget_item_id", null: false
    t.uuid "transaction_type_id"
    t.date "month", null: false
    t.string "kind", null: false
    t.decimal "planned_amount", precision: 15, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "carried_amount", precision: 15, scale: 2, default: "0.0", null: false
    t.boolean "overridden", default: false, null: false
    t.datetime "overridden_at"
    t.index ["budget_item_id"], name: "index_budget_entries_on_budget_item_id"
    t.index ["space_id", "budget_item_id", "month"], name: "index_budget_entries_on_space_item_month", unique: true
    t.index ["space_id", "month"], name: "index_budget_entries_on_space_id_and_month"
    t.index ["space_id"], name: "index_budget_entries_on_space_id"
    t.index ["transaction_type_id"], name: "index_budget_entries_on_transaction_type_id"
  end

  create_table "budget_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "space_id", null: false
    t.uuid "transaction_type_id"
    t.uuid "from_account_id"
    t.uuid "to_account_id"
    t.uuid "debt_id"
    t.string "kind", null: false
    t.decimal "amount", precision: 15, scale: 2, null: false
    t.string "frequency", null: false
    t.date "starts_on", null: false
    t.date "ends_on"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "rollover", default: false, null: false
    t.boolean "essential", default: true, null: false
    t.index ["debt_id"], name: "index_budget_items_on_debt_id"
    t.index ["from_account_id"], name: "index_budget_items_on_from_account_id"
    t.index ["space_id", "debt_id", "kind"], name: "index_budget_items_on_space_and_debt_active", unique: true, where: "(active AND (debt_id IS NOT NULL))"
    t.index ["space_id", "from_account_id", "to_account_id"], name: "index_budget_items_on_space_and_transfer_active", unique: true, where: "(active AND (from_account_id IS NOT NULL))"
    t.index ["space_id", "to_account_id"], name: "index_budget_items_on_space_and_dest_active_no_source", unique: true, where: "(active AND (from_account_id IS NULL) AND (to_account_id IS NOT NULL))"
    t.index ["space_id", "transaction_type_id"], name: "index_budget_items_on_space_and_type_active", unique: true, where: "(active AND (transaction_type_id IS NOT NULL))"
    t.index ["space_id"], name: "index_budget_items_on_space_id"
    t.index ["to_account_id"], name: "index_budget_items_on_to_account_id"
    t.index ["transaction_type_id"], name: "index_budget_items_on_transaction_type_id"
  end

  create_table "category_memories", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "space_id", null: false
    t.string "taxonomy_key", null: false
    t.string "tokens", default: [], null: false, array: true
    t.integer "confirmations", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["space_id", "tokens"], name: "index_category_memories_on_space_id_and_tokens", unique: true
    t.index ["space_id"], name: "index_category_memories_on_space_id"
  end

  create_table "cohorts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "campaign", null: false
    t.boolean "active", default: false, null: false
    t.string "whatsapp_group_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "registrations_closed", default: false, null: false
    t.index ["campaign"], name: "index_cohorts_on_campaign", unique: true
  end

  create_table "debts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.float "total_lent", default: 0.0, null: false
    t.float "total_reimbursed", default: 0.0, null: false
    t.text "note"
    t.string "status", default: "ongoing", null: false
    t.string "direction", default: "lent", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "space_id", null: false
    t.uuid "user_id"
    t.date "deadline"
    t.index ["space_id"], name: "index_debts_on_space_id"
    t.index ["status"], name: "index_debts_on_status"
    t.index ["user_id"], name: "index_debts_on_user_id"
  end

  create_table "goals", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.decimal "target_amount", precision: 15, scale: 2
    t.date "deadline"
    t.uuid "account_id", null: false
    t.uuid "space_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_goals_on_account_id", unique: true
    t.index ["space_id"], name: "index_goals_on_space_id"
  end

  create_table "invitations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "space_id", null: false
    t.uuid "invited_by_id", null: false
    t.string "email", null: false
    t.string "token", null: false
    t.datetime "accepted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["invited_by_id"], name: "index_invitations_on_invited_by_id"
    t.index ["space_id", "email"], name: "index_invitations_on_space_id_and_email", unique: true
    t.index ["space_id"], name: "index_invitations_on_space_id"
    t.index ["token"], name: "index_invitations_on_token", unique: true
  end

  create_table "learned_aliases", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "phrase", null: false
    t.string "taxonomy_key", null: false
    t.string "state", default: "candidate", null: false
    t.string "source", null: false
    t.integer "confirmations", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "space_id"
    t.string "display_phrase"
    t.index ["phrase", "space_id"], name: "index_learned_aliases_on_phrase_and_space", unique: true, where: "(space_id IS NOT NULL)"
    t.index ["phrase"], name: "index_learned_aliases_on_phrase_global", unique: true, where: "(space_id IS NULL)"
    t.index ["space_id"], name: "index_learned_aliases_on_space_id"
    t.index ["state"], name: "index_learned_aliases_on_state"
  end

  create_table "learned_keywords", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "phrase", null: false
    t.string "kind", null: false
    t.string "state", default: "candidate", null: false
    t.string "source", null: false
    t.integer "confirmations", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "space_id"
    t.string "display_phrase"
    t.index ["phrase", "space_id"], name: "index_learned_keywords_on_phrase_and_space", unique: true, where: "(space_id IS NOT NULL)"
    t.index ["phrase"], name: "index_learned_keywords_on_phrase_global", unique: true, where: "(space_id IS NULL)"
    t.index ["space_id"], name: "index_learned_keywords_on_space_id"
    t.index ["state"], name: "index_learned_keywords_on_state"
  end

  create_table "memberships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "space_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "reminder_enabled", default: false, null: false
    t.integer "reminder_hour", default: 20, null: false
    t.date "reminder_last_sent_on"
    t.datetime "reminder_declined_at"
    t.index ["space_id"], name: "index_memberships_on_space_id"
    t.index ["user_id", "space_id"], name: "index_memberships_on_user_id_and_space_id", unique: true
    t.index ["user_id"], name: "index_memberships_on_user_id"
  end

  create_table "meta_conversions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "event_name", null: false
    t.uuid "event_id", null: false
    t.datetime "created_at", null: false
    t.index ["user_id", "event_name"], name: "index_meta_conversions_on_user_id_and_event_name", unique: true
    t.index ["user_id"], name: "index_meta_conversions_on_user_id"
  end

  create_table "push_subscriptions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.text "endpoint", null: false
    t.string "p256dh", null: false
    t.string "auth", null: false
    t.string "user_agent"
    t.datetime "last_used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["endpoint"], name: "index_push_subscriptions_on_endpoint", unique: true
    t.index ["user_id"], name: "index_push_subscriptions_on_user_id"
  end

  create_table "quick_entry_attempts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "space_id", null: false
    t.uuid "user_id", null: false
    t.uuid "transaction_id"
    t.text "text", null: false
    t.string "locale"
    t.jsonb "rules_draft", default: {}, null: false
    t.boolean "ai_used", default: false, null: false
    t.jsonb "ai_draft"
    t.string "source", null: false
    t.string "outcome", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "corrections"
    t.datetime "mined_at"
    t.datetime "reviewed_at"
    t.index ["mined_at"], name: "index_quick_entry_attempts_on_mined_at"
    t.index ["outcome"], name: "index_quick_entry_attempts_on_outcome"
    t.index ["reviewed_at"], name: "index_quick_entry_attempts_on_reviewed_at"
    t.index ["space_id"], name: "index_quick_entry_attempts_on_space_id"
    t.index ["transaction_id"], name: "index_quick_entry_attempts_on_transaction_id"
    t.index ["user_id"], name: "index_quick_entry_attempts_on_user_id"
  end

  create_table "short_link_clicks", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "code", null: false
    t.string "campaign"
    t.text "user_agent"
    t.string "referer"
    t.uuid "user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_short_link_clicks_on_code"
    t.index ["user_id"], name: "index_short_link_clicks_on_user_id"
  end

  create_table "spaces", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "currency", default: "XOF"
    t.string "country"
    t.string "income_frequency"
    t.string "main_income_source"
    t.jsonb "financial_goals", default: []
    t.string "onboarding_current_step"
    t.uuid "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "locale"
    t.string "time_zone"
    t.decimal "monthly_income", precision: 15, scale: 2
    t.integer "savings_rate"
    t.index "user_id, lower((name)::text)", name: "index_spaces_on_user_id_and_lower_name", unique: true
    t.index ["user_id"], name: "index_spaces_on_user_id"
  end

  create_table "statement_import_lines", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "statement_import_id", null: false
    t.integer "position", null: false
    t.integer "capture_index", null: false
    t.string "status", null: false
    t.string "kind"
    t.decimal "amount", precision: 15, scale: 2
    t.decimal "fee", precision: 15, scale: 2
    t.string "currency"
    t.date "occurred_on"
    t.datetime "occurred_at"
    t.string "label"
    t.string "reference"
    t.decimal "balance", precision: 15, scale: 2
    t.uuid "account_id"
    t.uuid "counterpart_account_id"
    t.uuid "debt_id"
    t.boolean "needs_review", default: false, null: false
    t.jsonb "flags", default: [], null: false
    t.uuid "duplicate_of_id"
    t.uuid "existing_transaction_id"
    t.jsonb "extracted", default: {}, null: false
    t.string "decision", default: "pending", null: false
    t.uuid "created_transaction_id"
    t.jsonb "final"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "transaction_type_name"
    t.string "category_source"
    t.jsonb "categorization"
    t.index ["account_id"], name: "index_statement_import_lines_on_account_id"
    t.index ["counterpart_account_id"], name: "index_statement_import_lines_on_counterpart_account_id"
    t.index ["created_transaction_id"], name: "index_statement_import_lines_on_created_transaction_id"
    t.index ["debt_id"], name: "index_statement_import_lines_on_debt_id"
    t.index ["duplicate_of_id"], name: "index_statement_import_lines_on_duplicate_of_id"
    t.index ["existing_transaction_id"], name: "index_statement_import_lines_on_existing_transaction_id"
    t.index ["statement_import_id"], name: "index_statement_import_lines_on_statement_import_id"
  end

  create_table "statement_imports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "space_id", null: false
    t.uuid "user_id", null: false
    t.uuid "account_id"
    t.string "status", default: "reading", null: false
    t.string "source"
    t.string "model"
    t.jsonb "reads", default: [], null: false
    t.text "error"
    t.datetime "saved_at"
    t.datetime "undone_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_statement_imports_on_account_id"
    t.index ["space_id"], name: "index_statement_imports_on_space_id"
    t.index ["status"], name: "index_statement_imports_on_status"
    t.index ["user_id"], name: "index_statement_imports_on_user_id"
  end

  create_table "taxonomy_nodes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "key", null: false
    t.string "kind", null: false
    t.string "parent_key"
    t.string "name_en", null: false
    t.string "name_fr", null: false
    t.integer "position", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_taxonomy_nodes_on_key", unique: true
    t.index ["kind", "parent_key", "position"], name: "index_taxonomy_nodes_on_kind_and_parent_key_and_position"
  end

  create_table "transaction_types", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "kind", null: false
    t.float "budget_goal", default: 0.0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "space_id", null: false
    t.string "template_key"
    t.uuid "parent_id"
    t.index "lower((name)::text), space_id, kind", name: "index_transaction_types_on_lower_name_space_and_kind", unique: true
    t.index ["kind"], name: "index_transaction_types_on_kind"
    t.index ["parent_id"], name: "index_transaction_types_on_parent_id"
    t.index ["space_id", "template_key"], name: "index_transaction_types_on_space_and_template_key", unique: true, where: "(template_key IS NOT NULL)"
    t.index ["space_id"], name: "index_transaction_types_on_space_id"
  end

  create_table "transactions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "description", null: false
    t.text "note"
    t.float "amount", null: false
    t.date "transaction_date", null: false
    t.uuid "transaction_type_id", null: false
    t.uuid "account_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "debt_id"
    t.uuid "space_id", null: false
    t.uuid "user_id"
    t.uuid "transfer_group_id"
    t.uuid "fee_parent_id"
    t.string "label"
    t.uuid "statement_import_id"
    t.index ["account_id"], name: "index_transactions_on_account_id"
    t.index ["debt_id"], name: "index_transactions_on_debt_id"
    t.index ["fee_parent_id"], name: "index_transactions_on_fee_parent_id"
    t.index ["space_id"], name: "index_transactions_on_space_id"
    t.index ["statement_import_id"], name: "index_transactions_on_statement_import_id"
    t.index ["transaction_date"], name: "index_transactions_on_transaction_date"
    t.index ["transaction_type_id"], name: "index_transactions_on_transaction_type_id"
    t.index ["transfer_group_id"], name: "index_transactions_on_transfer_group_id"
    t.index ["user_id"], name: "index_transactions_on_user_id"
  end

  create_table "user_sessions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.datetime "last_seen_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["last_seen_at"], name: "index_user_sessions_on_last_seen_at"
    t.index ["user_id"], name: "index_user_sessions_on_user_id"
  end

  create_table "users", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "current_sign_in_at"
    t.datetime "last_sign_in_at"
    t.string "current_sign_in_ip"
    t.string "last_sign_in_ip"
    t.string "first_name"
    t.string "last_name"
    t.string "phone_number"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "otp_code"
    t.datetime "otp_sent_at"
    t.boolean "admin", default: false, null: false
    t.string "time_zone"
    t.jsonb "acquisition", default: {}, null: false
    t.datetime "confirmed_at"
    t.datetime "lifecycle_emails_unsubscribed_at"
    t.datetime "welcome_email_sent_at"
    t.datetime "last_active_at"
    t.datetime "statement_import_hint_dismissed_at"
    t.boolean "internal", default: false, null: false
    t.string "tracking_before"
    t.string "tracking_stop_reason"
    t.string "whatsapp_invite_state", default: "pending", null: false
    t.integer "whatsapp_invites_shown", default: 0, null: false
    t.datetime "whatsapp_invite_last_shown_at"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "accounts", "spaces"
  add_foreign_key "accounts", "users"
  add_foreign_key "activation_milestones", "users"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "activity_events", "users"
  add_foreign_key "admin_audit_logs", "users", column: "admin_user_id"
  add_foreign_key "budget_entries", "budget_items"
  add_foreign_key "budget_entries", "spaces"
  add_foreign_key "budget_entries", "transaction_types"
  add_foreign_key "budget_items", "accounts", column: "from_account_id"
  add_foreign_key "budget_items", "accounts", column: "to_account_id"
  add_foreign_key "budget_items", "debts"
  add_foreign_key "budget_items", "spaces"
  add_foreign_key "budget_items", "transaction_types"
  add_foreign_key "category_memories", "spaces"
  add_foreign_key "debts", "spaces"
  add_foreign_key "debts", "users"
  add_foreign_key "goals", "accounts"
  add_foreign_key "goals", "spaces"
  add_foreign_key "invitations", "spaces"
  add_foreign_key "invitations", "users", column: "invited_by_id"
  add_foreign_key "learned_aliases", "spaces"
  add_foreign_key "learned_keywords", "spaces"
  add_foreign_key "memberships", "spaces"
  add_foreign_key "memberships", "users"
  add_foreign_key "meta_conversions", "users"
  add_foreign_key "push_subscriptions", "users"
  add_foreign_key "quick_entry_attempts", "spaces"
  add_foreign_key "quick_entry_attempts", "transactions", on_delete: :nullify
  add_foreign_key "quick_entry_attempts", "users"
  add_foreign_key "short_link_clicks", "users"
  add_foreign_key "spaces", "users"
  add_foreign_key "statement_import_lines", "accounts", column: "counterpart_account_id", on_delete: :nullify
  add_foreign_key "statement_import_lines", "accounts", on_delete: :nullify
  add_foreign_key "statement_import_lines", "debts", on_delete: :nullify
  add_foreign_key "statement_import_lines", "statement_import_lines", column: "duplicate_of_id", on_delete: :nullify
  add_foreign_key "statement_import_lines", "statement_imports"
  add_foreign_key "statement_import_lines", "transactions", column: "created_transaction_id", on_delete: :nullify
  add_foreign_key "statement_import_lines", "transactions", column: "existing_transaction_id", on_delete: :nullify
  add_foreign_key "statement_imports", "accounts", on_delete: :nullify
  add_foreign_key "statement_imports", "spaces"
  add_foreign_key "statement_imports", "users"
  add_foreign_key "transaction_types", "spaces"
  add_foreign_key "transaction_types", "transaction_types", column: "parent_id"
  add_foreign_key "transactions", "accounts"
  add_foreign_key "transactions", "debts"
  add_foreign_key "transactions", "spaces"
  add_foreign_key "transactions", "statement_imports", on_delete: :nullify
  add_foreign_key "transactions", "transaction_types"
  add_foreign_key "transactions", "users"
  add_foreign_key "user_sessions", "users", on_delete: :cascade
end
