class CreateCatalogSources < ActiveRecord::Migration[7.2]
  def up
    create_table :catalog_sources do |t|
      t.string :origin, null: false
    end
    # Previous releases could only import from this origin. Never seed a fresh database.
    execute <<~SQL
      INSERT INTO catalog_sources (id, origin)
      SELECT 1, 'https://ft-datenbank.de'
      WHERE EXISTS (SELECT 1 FROM catalog_import_items)
         OR EXISTS (SELECT 1 FROM catalog_sync_states)
         OR EXISTS (SELECT 1 FROM catalog_revisions)
    SQL
  end

  def down
    drop_table :catalog_sources
  end
end
