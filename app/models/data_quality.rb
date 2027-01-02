# Articles with missing, contradictory or doubtful data. Everything is derived
# from the stored values, nothing is changed.
class DataQuality
	FIRST_YEAR = 1966 # fischertechnik started in 1966, earlier years are mostly placeholders.
	CHECKS = {
		"missing" => %w[without_number without_image without_year without_series],
		"contradictory" => %w[reversed_numbers reversed_period different_start],
		"doubtful" => %w[kit_elsewhere early_year placeholder_number shared_number]
	}.freeze
	# Digits that are not known are entered as X, unknown numbers as a dash.
	PLACEHOLDER = /\A-\z|\dX+\z/
	KITS = "Baukästen"

	Row = Struct.new(:id, :year, :image, :number, :group, :category, :root)

	def self.checks
		CHECKS.values.flatten
	end

	def initialize
		@categories = Category.all.index_by(&:id)
		@parents = @categories.values.filter_map(&:parent_id).to_set
	end

	# Main categories, the columns of the overview.
	def roots
		@categories.values.select { |category| category.parent_id.nil? }.sort_by(&:title)
	end

	def part_ids(check, root = nil)
		found = results[check]
		root ? found.fetch(root.id, []) : found.values.flatten
	end

	def count(check, root = nil)
		part_ids(check, root).size
	end

	private
		def results
			@results ||= Hash.new { |cache, check| cache[check] = find(check) }
		end

		def find(check)
			raise KeyError, check unless self.class.checks.include?(check)
			rows.select { |row| send(:"#{check}?", row) }.group_by(&:root).transform_values { |found| found.map(&:id) }
		end

		def rows
			@rows ||= Part.joins(:part_group).order(:id)
				.pluck(:id, :year, :image_id, :current_number, :part_group_id, "part_groups.category_id")
				.map { |values| Row.new(*values, root_of(values.last)) }
		end

		def root_of(id)
			id = @categories[id].parent_id while @categories[id].parent_id
			id
		end

		# An entry without a number ends the number before it and is fine. Only
		# without such a number the number is missing.
		def without_number?(row)
			entries = numbers.fetch(row.id, [])
			entries.empty? || entries.each_with_index.any? { |(number, _), index| number.blank? && (index.zero? || entries[index - 1].first.blank?) }
		end

		def without_image?(row)
			row.image.nil?
		end

		def without_year?(row)
			row.year.nil?
		end

		# Kits belong into a series, which is the second level below "Baukästen".
		def without_series?(row)
			category = @categories[row.category]
			return false unless @categories[row.root].title == KITS && @parents.include?(category.id)
			category.id == row.root || category.parent_id == row.root
		end

		# Only kits have a number of models or a part list, apart from some assembled
		# single parts.
		def kit_elsewhere?(row)
			@categories[row.root].title != KITS && kit_like.include?(row.id)
		end

		def kit_like
			@kit_like ||= Part.where.not(model_count: nil).pluck(:id).to_set | PartListEntry.distinct.pluck(:part_id)
		end

		# A number ends the year before the next entry. With two entries of one year
		# it ends before it begins.
		def reversed_numbers?(row)
			numbers.fetch(row.id, []).each_cons(2).any? { |(number, year), (_, following)| number.present? && following <= year }
		end

		def reversed_period?(row)
			periods.fetch(row.id, []).any? { |from, til| til && til < from }
		end

		def different_start?(row)
			start = periods.fetch(row.id, []).map(&:first).min
			!start.nil? && !row.year.nil? && start != row.year
		end

		def early_year?(row)
			!row.year.nil? && row.year < FIRST_YEAR
		end

		def placeholder_number?(row)
			row.number.to_s.strip.match?(PLACEHOLDER)
		end

		# Variants share a number on purpose, different groups usually do not.
		def shared_number?(row)
			shared_numbers.include?(row.number.to_s.strip)
		end

		def shared_numbers
			@shared_numbers ||= rows.reject { |row| row.number.blank? || placeholder_number?(row) }
				.group_by { |row| row.number.strip }.select { |_, members| members.map(&:group).uniq.many? }.keys.to_set
		end

		def numbers
			@numbers ||= PartHistNumber.where.not(year: nil).order(:part_id, :year, :id).pluck(:part_id, :number, :year)
				.group_by(&:first).transform_values { |entries| entries.map { |entry| entry.drop(1) } }
		end

		def periods
			@periods ||= ProdPeriod.where.not(from: nil).pluck(:part_id, :from, :until)
				.group_by(&:first).transform_values { |entries| entries.map { |entry| entry.drop(1) } }
		end
end
