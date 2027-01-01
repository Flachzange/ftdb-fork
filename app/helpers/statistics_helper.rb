module StatisticsHelper
	# Table cell with the number of entries, darker for more. Empty cells stay empty.
	def count_cell(count, path, label, tint: true)
		return tag.td unless count.positive?
		level = count >= 10 ? 3 : count >= 4 ? 2 : 1
		tag.td(link_to(count, path, title: "#{label}: #{count}"), class: ("level-#{level}" if tint))
	end

	def number_entries(part)
		part.hist_numbers.map { |entry| "#{entry.number.presence || t("statistics.no_number")} (#{entry.year || "–"})" }.join(", ")
	end

	def period_entries(part)
		part.prod_periods.map { |period| "#{period.from}-#{period.until}" }.join(", ")
	end
end
