json.content do
	json.array! @parts do |part|
		json.id part.id
		json.current_number part.current_number
		json.color1 part.color1
		json.color2 part.color2
		json.colors part.colors
		json.language part.language
		json.sfpartsid part.sfpartsid
		json.hist_numbers do
			json.array! part.hist_numbers do |histnum|
				json.number histnum.number
				json.year histnum.year
			end
		end
		json.remarks part.remarks
		json.part_group do
			json.title part.part_group.title
			json.remarks part.part_group.remarks
			json.weight part.part_group.weight
			json.category do
				json.full_title = part.part_group.category.full_title
			end
		end
	end
end
json.totalElements @totalElements
