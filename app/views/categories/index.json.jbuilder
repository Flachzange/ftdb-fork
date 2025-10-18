json.content do
	json.array! @categories do |category|
		json.id category&.id
		json.sfpartsid category&.sfpartsid
		json.title category&.title
		json.parent_id category&.parent_id
	end
end
