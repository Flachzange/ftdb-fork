class DataQualityController < ApplicationController
	PAGE_SIZE = 100

	before_action :signed_in_editor?
	before_action { @quality = DataQuality.new unless performed? }

	def index
	end

	def show
		@check = params[:check]
		raise ActiveRecord::RecordNotFound unless DataQuality.checks.include?(@check)
		if params[:category].present?
			@root = @quality.roots.find { |category| category.id.to_s == params[:category] } or raise ActiveRecord::RecordNotFound
		end
		ids = sorted_ids(@quality.part_ids(@check, @root))
		@pages = [ids.size.fdiv(PAGE_SIZE).ceil, 1].max
		@page = params[:page].to_s.to_i.clamp(1, @pages)
		ids = ids.slice((@page - 1) * PAGE_SIZE, PAGE_SIZE)
		@parts = Part.includes(:hist_numbers, :prod_periods, part_group: :category).where(id: ids).in_order_of(:id, ids)
	end

	private
		# Sorts by plain columns, so that only the articles of one page are loaded.
		def sorted_ids(ids)
			Part.joins(part_group: :category).where(id: ids)
				.pluck(:id, :current_number, "categories.title", :alternative_title, "part_groups.title")
				.sort_by { |id, number, category, own_title, title| [(number if @check == "shared_number").to_s, category, (own_title.presence || title).to_s.downcase, id] }
				.map(&:first)
		end
end
