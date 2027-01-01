module MasterDataHelper

	# Every stored value of the article page as [label, values]. The values are
	# listed one by one and never merged, rounded or derived, so that mistakes in
	# the data stay visible.
	def part_master_data(part)
		group = part.part_group
		rows = [
			[t("part.current_number"), [part.current_number.presence]],
			[t("part.hist_numbers", count: part.hist_numbers.size), part.hist_numbers.map { |entry| "#{entry.number.presence || t("part.no_number")} (#{entry.year || "–"})" }],
			[t("part.prod_periods", count: part.prod_periods.size), part.prod_periods.map { |period| "#{period.from}-#{period.until}" }],
			[t("part.colors"), [part_colors(part).presence]],
			[t("part.bio"), [t(part.bio, scope: "bio", default: "")]],
			[t("part.language"), [(t(part.language, scope: "languages") if part.language)]],
			[t("part.year"), [part.year]],
			[t("part.weight"), [exact_number(group.weight)]],
			[t("part.dimensions_order"), [part_dimensions(group)]]
		]
		rows << [t("part.model_count"), [exact_number(part.model_count)]] if part.is_box?
		rows << [t("part.price"), [part_price(part)]]
		rows.map { |label, values| [label, values.compact_blank] }
	end

	def part_colors(part)
		[part.color1, part.color2, part.color3].compact.map { |color| t(color, scope: "colors") }.join("/")
	end

	def part_other_numbers(part)
		part.hist_numbers.map(&:number).compact_blank.uniq - [part.current_number]
	end

	private
		def exact_number(value)
			number_with_precision(value, precision: 10, strip_insignificant_zeros: true, delimiter: "") unless value.nil?
		end

		# A missing measure keeps its place, otherwise nobody can tell which one it is.
		def part_dimensions(group)
			sizes = [group.length, group.width, group.height]
			sizes.map { |size| exact_number(size) || "–" }.join(" x ") if sizes.any?
		end

		def part_price(part)
			return if part.price.nil?
			value = number_to_currency(part.price, unit: part.price_currency, format: "%n %u")
			value += " (#{number_to_currency(part.base_price, unit: MoneyRails.default_currency, format: "%n %u")})" if part.price_currency != MoneyRails.default_currency
			value
		end
end
