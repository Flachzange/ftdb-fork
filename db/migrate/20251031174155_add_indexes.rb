class AddIndexes < ActiveRecord::Migration[7.2]
	def change
		add_index :parts, :part_group_id
		add_index :parts, :image_id

		add_index :part_list_entries, :part_id
		add_index :part_list_entries, :item_id

		add_index :part_hist_numbers, :part_id

		add_index :part_groups, :category_id

		add_index :my_parts, :user_id
		add_index :my_parts, :part_id

		add_index :categories, :parent_id

		add_index :attachments, :part_id
	end
end
