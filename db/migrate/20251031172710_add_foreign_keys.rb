class AddForeignKeys < ActiveRecord::Migration[7.2]
	def change
		add_foreign_key "parts", "part_groups", column: "part_group_id"
		#add_foreign_key "parts", "attachments", column: "image_id"

		add_foreign_key "part_list_entries", "parts", column: "part_id"
		add_foreign_key "part_list_entries", "parts", column: "item_id"

		add_foreign_key "part_hist_numbers", "parts", column: "part_id"

		add_foreign_key "part_groups", "categories", column: "category_id"

		add_foreign_key "my_parts", "users", column: "user_id"
		add_foreign_key "my_parts", "parts", column: "part_id"

		add_foreign_key "categories", "categories", column: "parent_id"

		add_foreign_key "attachments", "parts", column: "part_id"
	end
end
