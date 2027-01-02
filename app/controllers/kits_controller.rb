class KitsController < ApplicationController
	include KitTiles

	before_action { @catalog = KitCatalog.new }
	before_action(only: [:index, :year, :documents]) { @documents = DocumentCatalog.new }

	def index
		@decades = @catalog.decades.map { |decade| decade_tile(decade, decade_kits_path(decade)) }
		@series = @catalog.featured.map { |category| series_tile(category, series_kits_path(category)) }
		load_images(@decades + @series)
		@sections = @documents.sections.map { |section| document_tile(section) }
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

	def documents
		@section = params[:section]
		raise ActiveRecord::RecordNotFound unless @documents.sections.include?(@section)
	end

	def all_series
		@areas = @catalog.areas.map { |area, series| [area, series.map { |category| series_tile(category, series_kits_path(category)) }] }
		load_images(@areas.flat_map(&:last))
	end

	def series
		@series = Category.find(params[:id])
		@kits = @catalog.in_series(@series)
		raise ActiveRecord::RecordNotFound if @kits.empty?
		load_parts(@kits)
	end

	private
		def document_tile(section)
			cover = @documents.cover(section)
			@parts[cover.id] = cover if cover
			{ title: t(section, scope: "kit_tiles.documents"), text: span_text(@documents.span(section)), path: documents_kits_path(section), cover: cover&.id }
		end

		def load_parts(kits)
			@parts = find_parts(kits.flat_map { |kit| [kit.part_ids.first, kit.image_part_id] }.compact)
		end
end
