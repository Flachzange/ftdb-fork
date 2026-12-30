class CreateCatalogRevisions < ActiveRecord::Migration[7.2]
  def change
    create_table :catalog_revisions do |t|
      t.bigint :part_id, null: false
      t.integer :source_index, null: false
      t.datetime :effective_at
      t.json :article, null: false
      t.json :components, null: false
      t.datetime :created_at, null: false
      t.index [:part_id, :source_index], unique: true
    end
  end
end
