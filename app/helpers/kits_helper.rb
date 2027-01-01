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

	# Resized copy of the default image. Formats that cannot be resized are linked as they are.
	def kit_image(part)
		attachment = part&.image
		return tag.i(class: "bi bi-box-seam", aria: { hidden: true }) unless attachment&.url

		file = attachment.file
		source = file.attached? && file.variable? ? rails_representation_path(file.variant(resize_to_limit: [480, 360])) : attachment.url
		image_tag(source, alt: "", loading: "lazy")
	end
end
