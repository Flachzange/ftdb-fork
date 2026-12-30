class AddAlternativeTitleToParts < ActiveRecord::Migration[8.1]
  def change
    add_column :parts, :alternative_title, :string
  end
end
