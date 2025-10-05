class AddPartNumberToPartListEntry < ActiveRecord::Migration[7.2]
  def change
    add_column :part_list_entries, :part_number, :string
  end
end
