json.content do
	json.array! @parts do |part|
		json.partial! 'part', part: part
		if @user
			json.my_part do
				json.count @my_parts.select{|p| p.part.id == part.id}.first&.count
			end
		end
	end
end
json.totalElements @totalElements
