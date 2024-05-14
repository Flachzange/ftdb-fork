json.array! @partlist do |part|
	json.amount part.amount
	json.item do
		json.partial! 'part', part: part.item
	end
end
