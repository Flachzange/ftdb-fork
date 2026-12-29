class AddSourceInfoToCatalogImportItems < ActiveRecord::Migration[7.2]
  def change
    add_column :catalog_import_items, :source_info, :json
  end
end
