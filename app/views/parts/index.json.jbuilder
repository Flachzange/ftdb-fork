json.content do
	json.array! @parts do |part|
		json.partial! 'part', part: part
		if @user
			json.my_part do
				json.count @user.my_parts.where(:part => part.id).first&.count
			end
		end
	end
end
json.totalElements @totalElements
