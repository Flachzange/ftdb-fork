json.array! @partlist do |entry|
	json.amount entry.amount
	json.partial! 'part', part: entry.part_eager_all
end
