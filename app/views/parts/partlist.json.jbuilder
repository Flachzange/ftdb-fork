json.array! @partlist do |part|
	json.amount part.amount
	json.partial! 'part', part: part.item_eager_all
end
