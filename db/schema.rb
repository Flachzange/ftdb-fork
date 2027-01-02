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

ActiveRecord::Schema[7.2].define(version: 2027_01_02_110000) do
  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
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

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "attachments", force: :cascade do |t|
    t.integer "part_id"
    t.string "ftdb30TicketNumber"
    t.string "title"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "link"
    t.index ["part_id"], name: "index_attachments_on_part_id"
  end

  create_table "catalog_import_items", force: :cascade do |t|
    t.integer "part_group_id", null: false
    t.string "current_number"
    t.string "sfpartsid"
    t.datetime "completed_at"
    t.json "source_info"
  end

  create_table "catalog_revisions", force: :cascade do |t|
    t.bigint "part_id", null: false
    t.integer "source_index", null: false
    t.datetime "effective_at"
    t.json "article", null: false
    t.json "components", null: false
    t.datetime "created_at", null: false
    t.index ["part_id", "source_index"], name: "index_catalog_revisions_on_part_id_and_source_index", unique: true
  end

  create_table "catalog_sources", force: :cascade do |t|
    t.string "origin", null: false
  end

  create_table "catalog_sync_states", force: :cascade do |t|
    t.string "kind", null: false
    t.bigint "source_id", null: false
    t.string "core", null: false
    t.string "details"
    t.string "local", null: false
    t.datetime "missing_since"
    t.index ["kind", "source_id"], name: "index_catalog_sync_states_on_kind_and_source_id", unique: true
  end

  create_table "categories", force: :cascade do |t|
    t.string "title"
    t.integer "parent_id"
    t.string "sfpartsid"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "remarks"
    t.index ["parent_id", "title"], name: "index_categories_on_parent_id_and_title", unique: true
    t.index ["parent_id"], name: "index_categories_on_parent_id"
  end

  create_table "my_parts", force: :cascade do |t|
    t.integer "user_id"
    t.integer "part_id"
    t.integer "count"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "comment"
    t.index ["part_id"], name: "index_my_parts_on_part_id"
    t.index ["user_id"], name: "index_my_parts_on_user_id"
  end

  create_table "part_groups", force: :cascade do |t|
    t.string "title"
    t.float "weight"
    t.text "remarks"
    t.string "sfpartsid"
    t.integer "category_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.float "length"
    t.float "width"
    t.float "height"
    t.string "english_title"
    t.string "inlay"
    t.index ["category_id"], name: "index_part_groups_on_category_id"
  end

  create_table "part_hist_numbers", force: :cascade do |t|
    t.integer "part_id"
    t.integer "year"
    t.string "number"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["part_id"], name: "index_part_hist_numbers_on_part_id"
  end

  create_table "part_list_entries", force: :cascade do |t|
    t.integer "part_id"
    t.integer "item_id"
    t.integer "amount"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "part_number"
    t.index ["item_id"], name: "index_part_list_entries_on_item_id"
    t.index ["part_id"], name: "index_part_list_entries_on_part_id"
  end

  create_table "part_notes", force: :cascade do |t|
    t.integer "part_id", null: false
    t.text "body"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["part_id"], name: "index_part_notes_on_part_id", unique: true
  end

  create_table "part_supplements", force: :cascade do |t|
    t.integer "part_id", null: false
    t.integer "item_id", null: false
    t.string "kind", default: "instruction", null: false
    t.boolean "online_only", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["item_id"], name: "index_part_supplements_on_item_id"
    t.index ["part_id", "item_id"], name: "index_part_supplements_on_part_id_and_item_id", unique: true
  end

  create_table "parts", force: :cascade do |t|
    t.integer "part_group_id"
    t.integer "year"
    t.integer "color1"
    t.integer "color2"
    t.integer "language"
    t.text "remarks"
    t.string "current_number"
    t.string "sfpartsid"
    t.integer "ftdb30TicketNumber"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "image_id"
    t.integer "color3"
    t.boolean "bio", default: false
    t.integer "model_count"
    t.integer "price_cents"
    t.string "price_currency"
    t.decimal "base_price", precision: 30, scale: 10
    t.string "alternative_title"
    t.string "inlay"
    t.string "english_title"
    t.float "weight"
    t.float "length"
    t.float "width"
    t.float "height"
    t.boolean "own_english_title", default: false, null: false
    t.boolean "own_measures", default: false, null: false
    t.boolean "own_inlay", default: false, null: false
    t.index ["image_id"], name: "index_parts_on_image_id"
    t.index ["part_group_id"], name: "index_parts_on_part_group_id"
  end

  create_table "prod_periods", force: :cascade do |t|
    t.integer "part_id"
    t.integer "from"
    t.integer "until"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "snapshot_items", force: :cascade do |t|
    t.integer "snapshot_id", null: false
    t.string "item_type", null: false
    t.integer "item_id", null: false
    t.json "object", null: false
    t.datetime "created_at", null: false
    t.string "child_group_name"
    t.index ["item_type", "item_id"], name: "index_snapshot_items_on_item"
    t.index ["snapshot_id", "item_id", "item_type"], name: "index_snapshot_items_on_snapshot_id_and_item_id_and_item_type", unique: true
    t.index ["snapshot_id"], name: "index_snapshot_items_on_snapshot_id"
  end

  create_table "snapshots", force: :cascade do |t|
    t.string "item_type", null: false
    t.integer "item_id", null: false
    t.string "user_type"
    t.integer "user_id"
    t.string "identifier"
    t.json "metadata"
    t.datetime "created_at", null: false
    t.index ["identifier", "item_id", "item_type"], name: "index_snapshots_on_identifier_and_item_id_and_item_type", unique: true
    t.index ["identifier"], name: "index_snapshots_on_identifier"
    t.index ["item_type", "item_id"], name: "index_snapshots_on_item"
    t.index ["user_type", "user_id"], name: "index_snapshots_on_user"
  end

  create_table "users", force: :cascade do |t|
    t.string "auth_provider", default: "oauth", null: false
    t.string "email"
    t.string "password_digest"
    t.boolean "disabled", default: false, null: false
    t.integer "session_version", default: 0, null: false
    t.datetime "last_login_at"
    t.index ["username"], name: "unique_local_username", unique: true, where: "auth_provider = 'local'"
    t.string "username"
    t.integer "group"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "attachments", "parts"
  add_foreign_key "categories", "categories", column: "parent_id"
  add_foreign_key "my_parts", "parts"
  add_foreign_key "my_parts", "users"
  add_foreign_key "part_groups", "categories"
  add_foreign_key "part_hist_numbers", "parts"
  add_foreign_key "part_list_entries", "parts"
  add_foreign_key "part_list_entries", "parts", column: "item_id"
  add_foreign_key "part_notes", "parts", on_delete: :cascade
  add_foreign_key "part_supplements", "parts", column: "item_id", on_delete: :cascade
  add_foreign_key "part_supplements", "parts", on_delete: :cascade
  add_foreign_key "parts", "part_groups"
end
