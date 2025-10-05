json.array! @partlist do |part|
	json.amount part.amount
	json.part_number part.part_number
	json.partial! 'part', part: part.item_eager_all
end
