class AddModelCountToParts < ActiveRecord::Migration[7.2]
  def change
    add_column :parts, :model_count, :integer
  end
end
