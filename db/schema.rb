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

ActiveRecord::Schema[7.1].define(version: 2024_05_12_140241) do
  create_table "categories", force: :cascade do |t|
    t.string "title"
    t.integer "parent_id"
    t.string "sfpartsid"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "part_groups", force: :cascade do |t|
    t.string "title"
    t.float "weight"
    t.text "remarks"
    t.string "sfpartsid"
    t.integer "category_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "part_hist_numbers", force: :cascade do |t|
    t.integer "part_id"
    t.integer "year"
    t.string "number"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "part_list_entries", force: :cascade do |t|
    t.integer "part_id"
    t.integer "item_id"
    t.integer "amount"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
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
  end

end
