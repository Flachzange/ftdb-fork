class AddWidthAndHeightToPartGroups < ActiveRecord::Migration[7.2]
	def up
		add_column :part_groups, :width, :float
		add_column :part_groups, :height, :float

		PartGroup.all.each do |pg|
			match = /([\d\.,]+)x([\d\.,]+)x([\d\.,]+)/.match(pg.title)&.captures
			if !match.nil?
				if pg.length.nil?
					pg.length = match[0].sub(",", ".")
				end
				pg.width = match[1].sub(",", ".")
				pg.height = match[2].sub(",", ".")

				p "#{pg.title} length=#{pg.length}, width=#{pg.width}, height=#{pg.height}"
				pg.save!
			end
		end
	end

	def down
		remove_column :part_groups, :width
		remove_column :part_groups, :height
	end
end
