module DataQualityHelper
	# All entries as they are stored, including those that only end a number.
	def stored_numbers(part)
		part.hist_numbers.map { |entry| "#{entry.number.presence || t("data_quality.no_number")} (#{entry.year || "–"})" }.join(", ")
	end

	def stored_periods(part)
		part.prod_periods.map { |period| "#{period.from}-#{period.until}" }.join(", ")
	end
end
