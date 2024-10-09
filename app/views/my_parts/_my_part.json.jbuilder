json.my_part do
	json.partial! 'parts/part', part: my_part.part
end
json.count my_part.count
