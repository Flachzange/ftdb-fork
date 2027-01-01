class DataQualityController < ApplicationController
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
		@parts = Part.includes(:hist_numbers, :prod_periods, part_group: :category).where(id: @quality.part_ids(@check, @root)).sort_by do |part|
			[(part.current_number.to_s if @check == "shared_number").to_s, part.part_group.category.title, part.base_title.to_s.downcase, part.id]
		end
	end
end
