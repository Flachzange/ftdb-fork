class KitsController < ApplicationController
	before_action { @catalog = KitCatalog.new }

	def index
		@decades = @catalog.decades.map { |decade| decade_tile(decade) }
		@series = @catalog.featured.map { |category| series_tile(category) }
		load_images(@decades + @series)
	end

	def decade
		@decade = params[:decade].to_i
		@decades = @catalog.decades
		raise ActiveRecord::RecordNotFound unless @decades.include?(@decade)
		@tiles = @catalog.years(@decade).map do |year|
			kits = @catalog.in_year(year)
			{ title: year.to_s, text: series_names(kits), path: year_kits_path(year), cover: @catalog.cover(:years, year, kits) }
		end
		load_images(@tiles)
	end

	def year
		@year = params[:year].to_i
		@years = @catalog.all_years
		raise ActiveRecord::RecordNotFound unless @years.include?(@year)
		kits = @catalog.in_year(@year)
		grouped = kits.group_by(&:series)
		@areas = @catalog.areas.flat_map(&:last).filter_map { |category| [category, grouped[category.id]] if grouped.key?(category.id) }
		load_parts(kits)
	end

	def all_series
		@areas = @catalog.areas.map { |area, series| [area, series.map { |category| series_tile(category) }] }
		load_images(@areas.flat_map(&:last))
	end

	def series
		@series = Category.find(params[:id])
		@kits = @catalog.in_series(@series)
		raise ActiveRecord::RecordNotFound if @kits.empty?
		load_parts(@kits)
	end

	private
		def decade_tile(decade)
			kits = @catalog.in_decade(decade)
			{ title: helpers.decade_title(decade), text: series_names(kits), path: decade_kits_path(decade), cover: @catalog.cover(:decades, decade, kits) }
		end

		def series_tile(category)
			from, to = @catalog.span(category)
			text = from == to ? from.to_s : t("kit_tiles.span", from: from, to: to)
			{ title: helpers.series_title(@catalog, category), text: text, path: series_kits_path(category),
				cover: @catalog.cover(:series, category.id, @catalog.in_series(category)) }
		end

		def series_names(kits)
			@catalog.series_of(kits).first(3).map { |category| category.title.strip }.join(", ")
		end

		def load_images(tiles)
			@parts = find_parts(tiles.filter_map { |tile| tile[:cover] })
		end

		def load_parts(kits)
			@parts = find_parts(kits.flat_map { |kit| [kit.part_ids.first, kit.image_part_id] }.compact)
		end

		def find_parts(ids)
			Part.includes(:part_group, image: { file_attachment: :blob }).where(id: ids).index_by(&:id)
		end
end
