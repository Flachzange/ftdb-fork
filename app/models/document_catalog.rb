# Catalogues, price lists and club magazines shown next to the kits. The sections
# and their categories are configured in config/kit_tiles.yml.
class DocumentCatalog
	SECTIONS = KitCatalog::TILES["documents"].freeze

	# Articles of a variant group with the same name, usually translations.
	Document = Struct.new(:title, :parts) do
		def image_part
			parts.find { |part| DocumentCatalog.image?(part) }
		end
	end

	# A number without a value only ends the previous one. All others, and the
	# first year, are issues of the document.
	def self.editions(part)
		years = part.hist_numbers.reject { |entry| entry.number.blank? }.map(&:year)
		[*years, part.year].compact.uniq.select { |year| year >= KitCatalog::FIRST_YEAR }.sort
	end

	def self.image?(part)
		attachment = part.image or return false
		attachment.file.attached? ? attachment.file.image? : attachment.link.present?
	end

	def initialize
		@categories = Category.all.index_by(&:id)
		@children = @categories.values.group_by(&:parent_id)
	end

	# Sections that hold at least one article, in configured order.
	def sections
		SECTIONS.keys.select { |section| documents(section).any? }
	end

	def documents(section)
		by_section.fetch(section, [])
	end

	# Documents of all sections with an issue in that year, reduced to its articles.
	def in_year(year)
		sections.flat_map { |section| documents(section) }.filter_map do |document|
			parts = document.parts.select { |part| self.class.editions(part).include?(year) }
			Document.new(document.title, parts) if parts.any?
		end
	end

	def category_ids
		SECTIONS.values.flat_map { |config| config["categories"] }.flat_map { |id| descendants(id) }
	end

	def span(section)
		documents(section).flat_map(&:parts).flat_map { |part| self.class.editions(part) }.minmax.compact
	end

	# The configured article if it belongs to the section and has an image,
	# otherwise the first one with an image.
	def cover(section)
		candidates = documents(section).flat_map(&:parts).select { |part| self.class.image?(part) }
		candidates.find { |part| part.id == SECTIONS[section]["cover"] } || candidates.first
	end

	private
		def by_section
			@by_section ||= begin
				ids = SECTIONS.transform_values { |config| config["categories"].flat_map { |id| descendants(id) } }
				parts = Part.includes(:hist_numbers, part_group: :category, image: { file_attachment: :blob })
					.where(part_groups: { category_id: ids.values.flatten }).references(:part_groups).group_by { |part| part.part_group.category_id }
				ids.transform_values { |categories| group(parts.values_at(*categories).compact.flatten) }
			end
		end

		def group(parts)
			documents = parts.group_by { |part| [part.part_group_id, part.alternative_title] }.values.map do |members|
				# German articles mostly have no language.
				members = members.sort_by { |part| [[nil, :de].include?(part.language) ? 0 : 1, part.year || Float::INFINITY, part.id] }
				Document.new(title(members.first), members)
			end
			documents.sort_by { |document| [document.parts.flat_map { |part| self.class.editions(part) }.min || Float::INFINITY, document.title, document.parts.first.id] }
		end

		# Names in a subcategory such as "Prospekt" leave out the kind of document.
		def title(part)
			category = part.part_group.category
			name = part.base_title
			configured = SECTIONS.values.any? { |config| config["categories"].include?(category.id) }
			configured || name.downcase.include?(category.title.downcase) ? name : "#{category.title} #{name}"
		end

		def descendants(id)
			return [] unless @categories.key?(id)
			[id] + @children.fetch(id, []).flat_map { |category| descendants(category.id) }
		end
end
