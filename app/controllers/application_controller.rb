class ApplicationController < ActionController::Base
	include ApplicationHelper
	protect_from_forgery unless: -> { request.format.json? }
	before_action :set_user

	def about
		render "/about"
	end

	private
		def set_user
			@user = get_user
		end
end
