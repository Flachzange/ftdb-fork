class MyPartsController < ApplicationController
	include ApplicationHelper
	before_action :signed_in_user?

	def index
	end
end
