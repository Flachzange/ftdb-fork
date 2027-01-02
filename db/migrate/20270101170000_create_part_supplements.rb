class CreatePartSupplements < ActiveRecord::Migration[8.1]
  def change
    create_table :part_supplements do |t|
      t.integer :part_id, null: false
      t.integer :item_id, null: false
      t.string :kind, null: false, default: "instruction"
      t.boolean :online_only, null: false, default: false
      t.timestamps
    end
    add_index :part_supplements, [:part_id, :item_id], unique: true
    add_index :part_supplements, :item_id
    # Cascade so that an older application version, which does not know this
    # table, can still delete parts after a code rollback.
    add_foreign_key :part_supplements, :parts, on_delete: :cascade
    add_foreign_key :part_supplements, :parts, column: :item_id, on_delete: :cascade
  end
end
