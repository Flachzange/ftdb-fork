module MasterDataHelper

	# The master data as [label, values], without what already stands above the
	# list: number, year and, if set, colour and language. Empty fields stay in the
	# list and numbers are not rounded.
	def part_master_data(part)
		numbers = part_number_periods(part)
		rows = []
		rows << [t("part.hist_numbers", count: part.hist_numbers.size), numbers] unless numbers == ["#{part.current_number} (#{part.year})"]
		rows << [t("part.prod_periods", count: part.prod_periods.size), part.prod_periods.map { |period| "#{period.from}-#{period.until}" }]
		rows << [t("part.colors"), []] if part_colors(part).blank?
		rows << [t("part.bio"), [t(part.bio, scope: "bio", default: "")]]
		rows << [t("part.language"), []] if part.language.nil?
		rows << [t("part.weight"), [exact_number(part.effective(:weight))]]
		rows << [t("part.dimensions"), [part_dimensions(part)]]
		rows << [t("part.model_count"), [exact_number(part.model_count)]] if part.is_box?
		rows << [t("part.inlay"), [t(part.effective(:inlay), scope: "part.inlays")]] if part.effective(:inlay)
		rows << [t("part.price"), [part_price(part)]]
		rows.map { |label, values| [label, values.compact_blank] }
	end

	def part_colors(part)
		[part.color1, part.color2, part.color3].compact.map { |color| t(color, scope: "colors") }.join("/")
	end

	def part_other_numbers(part)
		part.hist_numbers.map(&:number).compact_blank.uniq - [part.current_number]
	end

	# Same periods as formatHistNumbers in common.mjs: an entry without a number
	# ends the number before it. Without such a number it is information of its
	# own and gets a line.
	def part_number_periods(part)
		entries = part.hist_numbers.sort_by.with_index { |entry, index| [entry.year || 0, index] }
		entries.each_with_index.filter_map do |entry, index|
			if entry.number.present?
				last = entries[index + 1]&.year&.pred
				last = nil if last == entry.year
				"#{entry.number} (#{[entry.year || "–", last].compact.join("-")})"
			elsif index.zero? || entries[index - 1].number.blank?
				"#{t("part.no_number")} (#{entry.year || "–"})"
			end
		end
	end

	private
		def exact_number(value)
			number_with_precision(value, precision: 10, strip_insignificant_zeros: true, delimiter: "") unless value.nil?
		end

		# Incomplete measures are named, otherwise nobody can tell them apart.
		def part_dimensions(part)
			sizes = %i[length width height].index_with { |name| part.effective(name) }.compact.transform_values { |size| exact_number(size) }
			return sizes.values.join("x") if sizes.size == 3
			sizes.map { |name, size| "#{t(name, scope: "part.sizes")} #{size}" }.join(", ")
		end

		def part_price(part)
			return if part.price.nil?
			value = number_to_currency(part.price, unit: part.price_currency, format: "%n %u")
			value += " (#{number_to_currency(part.base_price, unit: MoneyRails.default_currency, format: "%n %u")})" if part.price_currency != MoneyRails.default_currency
			value
		end
end
