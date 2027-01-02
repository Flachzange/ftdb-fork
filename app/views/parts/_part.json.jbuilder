json.id part.id
json.base_title part.base_title
json.alternative_title part.alternative_title
json.current_number part.current_number
json.bio part.bio
json.color1 part.color1
json.color2 part.color2
json.color3 part.color3
json.colors part.colors
json.language part.language
json.year part.year
json.sfpartsid part.sfpartsid
json.changedate [part&.updated_at, part&.part_group&.updated_at].filter{|a| !a.nil?}.max
json.model_count part.model_count
%w[english_title inlay weight length width height].each { |name| json.set! name, part.effective(name) }
json.hist_numbers do
	json.array! part.hist_numbers do |histnum|
		json.number histnum.number
		json.year histnum.year
	end
end
json.prod_periods do
	json.array! part.prod_periods do |pp|
		json.from pp.from
		json.until pp.until
	end
end
json.remarks part.remarks
json.part_group do
	json.id part.part_group&.id
	json.title part.part_group&.title
	json.english_title part.part_group&.english_title
	json.remarks part.part_group&.remarks
	json.weight part.part_group&.weight
	json.length part.part_group&.length
	json.width part.part_group&.width
	json.height part.part_group&.height
	json.inlay part.part_group&.inlay
	json.category do
		json.partial! 'categories/category', category: part.part_group&.category
	end
end
json.ftdb30TicketNumber part.ftdb30TicketNumber
if part.image
	json.image part.image.url
end
json.price do
	json.foreign_price part.price&.to_f
	json.foreign_currency part.price_currency
	json.base_price part.base_price&.to_f
end
