class CategoriesController < ApplicationController
	def show
		@category = Category.find(params[:id])
	end

	def showsfpartsid
		@category = Category.find_by_sfpartsid(params[:id])
		render :action => 'show'
	end
end
