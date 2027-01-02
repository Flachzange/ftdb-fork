class AddEnglishTitleToPartGroups < ActiveRecord::Migration[7.2]
	def change
		add_column :part_groups, :english_title, :string
	end
end
