class CreateCatalogImportItems < ActiveRecord::Migration[7.2]
  def change
    # The primary key is the original part ID. No changes to upstream models.
    create_table :catalog_import_items do |t|
      t.integer :part_group_id, null: false
      t.string :current_number
      t.string :sfpartsid
      t.datetime :completed_at
    end
  end
end
