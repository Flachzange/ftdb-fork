class SetPartNumberInPartListEntry < ActiveRecord::Migration[7.2]
	def change
		PartListEntry.all.each do |e|
			e.part_number = e.item.number_at(e.part.year)
			e.save
		end
	end
end
