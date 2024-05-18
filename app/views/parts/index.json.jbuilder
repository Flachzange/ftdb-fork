json.content do
	json.array! @parts do |part|
		json.partial! 'part', part: part
	end
end
json.totalElements @totalElements
