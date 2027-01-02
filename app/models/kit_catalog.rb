# Groups the kits by release year and series for the tiles on the start page.
# Variants of a group count as one kit, released in their earliest year. Variants
# with a name of their own are separate kits.
#
# Limited to the given articles, every variant is a kit of its own: a collector
# owns a certain edition.
class KitCatalog
	FIRST_YEAR = 1966 # Earlier years are placeholders, fischertechnik started in 1966.
	TILES = YAML.load_file(Rails.root.join("config/kit_tiles.yml")).freeze

	Kit = Struct.new(:part_ids, :image_part_id, :year, :editions, :series, :area, :model_count) do
		def dated?
			!year.nil? && year >= FIRST_YEAR
		end
	end

	def self.root
		Category.find_by(parent_id: nil, title: TILES["root"])
	end

	def self.available?
		category = root
		!category.nil? && Part.joins(:part_group).exists?(part_groups: { category_id: category.all_categories.map(&:id) })
	end

	attr_reader :root

	def initialize(part_ids = nil)
		@part_ids = part_ids
		@root = self.class.root or raise ActiveRecord::RecordNotFound
		@categories = Category.all.index_by(&:id)
		@children = @categories.values.group_by(&:parent_id)
	end

	# Those of the articles the catalog is limited to that are kits.
	def part_ids
		kits.flat_map(&:part_ids)
	end

	def kits
		@kits ||= rows.group_by { |row| @part_ids ? row[:id] : [row[:part_group_id], row[:alternative_title].presence] }.values.map { |variants| build(variants) }
	end

	def decades
		dated.keys.map { |year| year / 10 * 10 }.uniq.sort
	end

	def years(decade)
		dated.keys.select { |year| year / 10 * 10 == decade }.sort
	end

	def all_years
		dated.keys.sort
	end

	def in_year(year)
		dated.fetch(year, [])
	end

	def in_decade(decade)
		years(decade).flat_map { |year| in_year(year) }
	end

	def in_series(category)
		by_series.fetch(category.id, []).sort_by { |kit| [kit.dated? ? kit.year : Float::INFINITY, kit.part_ids.first] }
	end

	# Series of the kits, the most frequent first.
	def series_of(kits)
		kits = preferred(kits)
		named = kits.reject { |kit| remainder?(@categories[kit.series]) }
		(named.presence || kits).group_by(&:series).sort_by { |id, members| [-members.size, title(id)] }.map { |id, _| @categories[id] }
	end

	# Areas with their series in order of appearance.
	def areas
		by_series.keys.group_by { |id| area_of(id) }.map do |area, ids|
			[@categories[area], ids.sort_by { |id| [first_year(id), title(id)] }.map { |id| @categories[id] }]
		end.sort_by { |area, _| [secondary?(area.id) || area == root ? 1 : 0, area.title] }
	end

	def featured
		chosen = TILES["featured"].filter_map { |id| @categories[id] if by_series.key?(id) }
		return chosen if chosen.any?
		by_series.reject { |id, _| secondary?(area_of(id)) }.max_by(12) { |_, members| members.size }
			.map(&:first).sort_by { |id| [first_year(id), title(id)] }.map { |id| @categories[id] }
	end

	def span(category)
		in_series(category).select(&:dated?).map(&:year).minmax.compact
	end

	# Kits that lie directly in a category with further series.
	def remainder?(category)
		category == root || (category.parent_id == root.id && @children.key?(category.id))
	end

	# Areas that are less important for the overview.
	def secondary?(id)
		TILES["secondary"].include?(id)
	end

	# Article whose image represents the tile. Without a usable entry in
	# config/kit_tiles.yml the choice is fixed by the data, not random.
	def cover(type, key, kits)
		kits = kits.select(&:image_part_id)
		chosen = TILES.dig(type.to_s, key)
		kit = kits.find { |candidate| candidate.part_ids.include?(chosen) }
		return (images.include?(chosen) ? chosen : kit.image_part_id) if kit
		preferred(kits).min_by { |candidate| [-candidate.model_count, candidate.part_ids.first] }&.image_part_id
	end

	private
		def rows
			columns = [:id, :part_group_id, :alternative_title, :year, :model_count, "part_groups.category_id"]
			names = [:id, :part_group_id, :alternative_title, :year, :model_count, :category_id]
			parts = @part_ids ? Part.where(id: @part_ids) : Part
			parts.joins(:part_group).where(part_groups: { category_id: descendants(root.id) }).order(:id).pluck(*columns).map { |values| names.zip(values).to_h }
		end

		def build(variants)
			variants = variants.sort_by { |row| [row[:year] || Float::INFINITY, row[:id]] }
			years = variants.filter_map { |row| row[:year] }.uniq
			path = path_of(variants.first[:category_id])
			Kit.new(
				part_ids: variants.map { |row| row[:id] },
				image_part_id: variants.map { |row| row[:id] }.find { |id| images.include?(id) },
				year: years.first, editions: years.drop(1),
				series: path[1] || path[0] || root.id, area: path[0] || root.id,
				model_count: variants.filter_map { |row| row[:model_count] }.max || 0
			)
		end

		# Articles with a default image. Attachments are either files or links.
		def images
			@images ||= Part.joins(image: :file_blob).where("active_storage_blobs.content_type LIKE 'image/%'").pluck(:id).to_set |
				Part.joins(:image).where.not(attachments: { link: [nil, ""] }).pluck(:id)
		end

		def dated
			@dated ||= kits.select(&:dated?).group_by(&:year)
		end

		def by_series
			@by_series ||= kits.group_by(&:series)
		end

		def preferred(kits)
			primary = kits.reject { |kit| secondary?(kit.area) }
			primary.any? ? primary : kits
		end

		def descendants(id)
			[id] + @children.fetch(id, []).flat_map { |category| descendants(category.id) }
		end

		# Categories below the root, from the area down to the given category.
		def path_of(id)
			path = []
			while id != root.id
				path.unshift(id)
				id = @categories[id].parent_id
			end
			path
		end

		def area_of(id)
			path_of(id).first || root.id
		end

		def title(id)
			@categories[id].title
		end

		def first_year(id)
			by_series[id].select(&:dated?).map(&:year).min || Float::INFINITY
		end
end
