# Tiles for decades and series, built from the kits in @catalog.
module KitTiles
	private
		def decade_tile(decade, path)
			kits = @catalog.in_decade(decade)
			{ title: helpers.decade_title(decade), text: series_names(kits), path: path, cover: @catalog.cover(:decades, decade, kits) }
		end

		def series_tile(category, path)
			{ title: helpers.series_title(@catalog, category), text: span_text(@catalog.span(category)), path: path,
				cover: @catalog.cover(:series, category.id, @catalog.in_series(category)) }
		end

		def span_text((from, to))
			from == to ? from.to_s : t("kit_tiles.span", from: from, to: to)
		end

		def series_names(kits)
			@catalog.series_of(kits).first(3).map { |category| category.title.strip }.join(", ")
		end

		def load_images(tiles)
			@parts = find_parts(tiles.filter_map { |tile| tile[:cover] })
		end

		def find_parts(ids)
			Part.includes(:part_group, image: { file_attachment: :blob }).where(id: ids).index_by(&:id)
		end
end
