json.array! @categories do |category|
	json.id category&.id
	json.sfpartsid category&.sfpartsid
	json.title category&.title
	json.parent_id category&.parent_id
	json.remarks category&.remarks
end
