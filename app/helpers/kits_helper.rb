module KitsHelper
	def decade_title(decade)
		first = KitCatalog::FIRST_YEAR
		return t("kit_tiles.first_decade", from: first, to: decade + 9) if first.between?(decade + 1, decade + 9)
		t("kit_tiles.decade", decade: decade)
	end

	def series_title(catalog, category)
		title = category.title.strip
		catalog.remainder?(category) ? t("kit_tiles.other", name: title) : title
	end

	# Numbers, years and translations. Within a year only what belongs to it.
	def document_details(document, year)
		part = document.parts.first
		number = year ? part.hist_numbers.select { |entry| entry.year == year }.filter_map { |entry| entry.number.presence }.first : part.current_number
		years = document.parts.flat_map { |member| DocumentCatalog.editions(member) }.uniq.sort unless year
		# Placeholder years are shown as they are stored.
		years = [part.year || t("kit_tiles.without_year")] if years&.empty?
		languages = document.parts.filter_map(&:language).uniq.map { |language| t(language, scope: "languages") }.join(", ").presence
		languages = t("kit_tiles.also_in", languages: languages) if languages && part.language.nil?
		[(number unless number == "-"), years&.join(", "), languages].compact_blank.join(" · ")
	end

	# Resized copy of the default image. Formats that cannot be resized are linked as they are.
	def kit_image(part)
		attachment = part&.image
		return tag.i(class: "bi bi-box-seam", aria: { hidden: true }) unless attachment&.url

		file = attachment.file
		source = file.attached? && file.variable? ? rails_representation_path(file.variant(resize_to_limit: [480, 360])) : attachment.url
		image_tag(source, alt: "", loading: "lazy")
	end
end
