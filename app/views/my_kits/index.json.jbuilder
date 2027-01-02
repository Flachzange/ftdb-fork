json.array! @my_kits || [] do |my_kit|
	json.partial! 'my_parts/my_part', my_part: my_kit
end
