# The kits a user entered as owned, without the parts they contain.
class MyKitsController < ApplicationController
	include KitTiles

	helper KitsHelper
	before_action :signed_in_user?
	before_action :load_catalog

	def index
		respond_to do |format|
			format.html do
				@decades = (@catalog&.decades || []).map { |decade| decade_tile(decade, decade_my_kits_path(decade)) }
				series = @catalog ? @catalog.areas.flat_map(&:last) : []
				@series = series.map { |category| series_tile(category, series_my_kits_path(category)) }
				load_images(@decades + @series)
			end
			# The table also shows kits that only have a comment.
			format.json { @my_kits = my_kits(KitCatalog.new(@user.my_parts.pluck(:part_id)).kits, @user.my_parts) if @catalog }
			format.pdf do
				rows = my_kits.map { |entry| { part: entry.part, part_number: entry.part.current_number, amount: entry.count, comment: entry.comment } }
				pdf = PartPdf.new(rows).header(t("nav.mykits")).table
				send_data pdf.render, filename: "#{I18n.transliterate(t('nav.mykits'))}.pdf", type: "application/pdf"
			end
		end
	end

	def all
		@my_kits = my_kits
	end

	def table
	end

	def decade
		@decade = params[:decade].to_i
		@decades = @catalog&.decades || []
		raise ActiveRecord::RecordNotFound unless @decades.include?(@decade)
		@my_kits = my_kits(@catalog.in_decade(@decade))
	end

	def series
		@series = Category.find(params[:id])
		kits = @catalog&.in_series(@series)
		raise ActiveRecord::RecordNotFound if kits.blank?
		@my_kits = my_kits(kits)
	end

	private
		def load_catalog
			@catalog = KitCatalog.new(owned.pluck(:part_id)) if KitCatalog.root
		end

		def owned
			@user.my_parts.where("my_parts.count > 0")
		end

		# By year, undated kits last.
		def my_kits(kits = @catalog&.kits || [], entries = owned)
			entries.where(part_id: kits.flat_map(&:part_ids))
				.includes(part: [:hist_numbers, :prod_periods, part_group: :category, image: { file_attachment: :blob }])
				.sort_by { |my_kit| [my_kit.part.year || Float::INFINITY, my_kit.part.base_title, my_kit.part_id] }
		end
end
