class CreateCatalogSyncStates < ActiveRecord::Migration[7.2]
  def change
    create_table :catalog_sync_states do |t|
      t.string :kind, null: false
      t.bigint :source_id, null: false
      t.string :core, null: false
      t.string :details
      t.string :local, null: false
      t.datetime :missing_since
      t.index [:kind, :source_id], unique: true
    end
  end
end
