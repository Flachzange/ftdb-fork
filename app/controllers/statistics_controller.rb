class StatisticsController < ApplicationController
	def index
		return unless KitCatalog.root
		@catalog = KitCatalog.new
		@documents = DocumentCatalog.new
		@years = (KitCatalog::FIRST_YEAR..(@catalog.all_years.last || KitCatalog::FIRST_YEAR)).to_a
	end
end
