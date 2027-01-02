# A variant may differ from its group. The flags tell an unknown own value from
# one that is the same for all variants.
class AllowOwnValuesForParts < ActiveRecord::Migration[7.2]
	def up
		add_column :part_groups, :inlay, :string
		add_column :parts, :english_title, :string
		%i[weight length width height].each { |name| add_column :parts, name, :float }
		%i[own_english_title own_measures own_inlay].each { |name| add_column :parts, name, :boolean, default: false, null: false }
		execute "UPDATE parts SET own_inlay = #{connection.quoted_true} WHERE inlay IS NOT NULL"
	end

	def down
		remove_column :part_groups, :inlay
		%i[english_title weight length width height own_english_title own_measures own_inlay].each { |name| remove_column :parts, name }
	end
end
