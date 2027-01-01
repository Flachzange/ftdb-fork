class StatisticsController < ApplicationController
	before_action do
		@catalog = KitCatalog.new if KitCatalog.root
		@documents = DocumentCatalog.new
		@gaps = DataGaps.new(kits: @catalog, documents: @documents)
	end

	def index
		@years = (KitCatalog::FIRST_YEAR..(@catalog&.all_years&.last || KitCatalog::FIRST_YEAR)).to_a
	end

	def show
		@list, @group = params.values_at(:list, :group)
		raise ActiveRecord::RecordNotFound unless DataGaps::LISTS.include?(@list) && DataGaps::GROUPS.include?(@group)
		@parts = Part.includes(:hist_numbers, :prod_periods, part_group: :category).where(id: @gaps.part_ids(@list, @group))
			.sort_by { |part| [part.part_group.category.title, part.base_title.to_s.downcase, part.id] }
	end
end
