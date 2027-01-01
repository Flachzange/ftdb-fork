# Articles with missing or contradictory data, listed on the statistics page.
class DataGaps
	LISTS = %w[without_year early_year without_image without_series without_number reversed_period].freeze
	GROUPS = %w[kits documents others].freeze

	def initialize(kits: nil, documents: DocumentCatalog.new)
		@kits = kits
		@kit_categories = kits ? kits.category_ids.to_set : Set.new
		@document_categories = documents.category_ids.to_set
	end

	def count(list, group)
		part_ids(list, group).size
	end

	def part_ids(list, group)
		lists.fetch(list).fetch(group, [])
	end

	private
		def lists
			@lists ||= LISTS.index_with { |list| rows.select { |row| send(:"#{list}?", row) }.group_by { |row| row[:group] }.transform_values { |found| found.map { |row| row[:id] } } }
		end

		def rows
			@rows ||= Part.joins(:part_group).order(:id).pluck(:id, :year, :image_id, "part_groups.category_id").map do |id, year, image, category|
				{ id: id, year: year, image: image, category: category, group: group_of(category) }
			end
		end

		def group_of(category)
			return "kits" if @kit_categories.include?(category)
			@document_categories.include?(category) ? "documents" : "others"
		end

		def without_year?(row)
			row[:year].nil?
		end

		def early_year?(row)
			!row[:year].nil? && row[:year] < KitCatalog::FIRST_YEAR
		end

		def without_image?(row)
			row[:image].nil?
		end

		def without_series?(row)
			row[:group] == "kits" && @kits.without_series?(row[:category])
		end

		# An entry without a number ends the number before it and is fine. Only
		# without such a number the number is missing.
		def without_number?(row)
			entries = numbers.fetch(row[:id], [])
			entries.each_with_index.any? { |(number, _), index| number.blank? && (index.zero? || entries[index - 1].first.blank?) }
		end

		# A number ends the year before the next entry. Two entries of one year
		# therefore show as a period that ends before it begins.
		def reversed_period?(row)
			reversed_periods.include?(row[:id]) ||
				numbers.fetch(row[:id], []).each_cons(2).any? { |(number, year), (_, following)| number.present? && following <= year }
		end

		def numbers
			@numbers ||= PartHistNumber.where.not(year: nil).order(:part_id, :year, :id).pluck(:part_id, :number, :year)
				.group_by(&:first).transform_values { |entries| entries.map { |entry| entry.drop(1) } }
		end

		def reversed_periods
			@reversed_periods ||= ProdPeriod.where(ProdPeriod.arel_table[:until].lt(ProdPeriod.arel_table[:from])).pluck(:part_id).to_set
		end
end
