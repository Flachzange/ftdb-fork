json.content do
	json.array! @my_parts do |my_part|
		json.partial! 'my_part', my_part: my_part
	end
end
