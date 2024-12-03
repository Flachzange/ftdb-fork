json.content do
	json.array! @parts do |part|
		json.partial! 'part', part: part
		if defined? @my_parts
			json.my_part do
				json.count @my_parts.find{|p| p.part.id == part.id}&.count
			end
		end
	end
end
json.totalElements @totalElements
