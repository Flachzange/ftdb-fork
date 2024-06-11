class ApplicationController < ActionController::Base
	protect_from_forgery unless: -> { request.format.json? }

	def about
		render "/about"
	end
end
