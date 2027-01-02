class ApplicationController < ActionController::Base
	include ApplicationHelper
	protect_from_forgery unless: -> { request.format.json? }

	before_action do
		@user = get_user
		if @user&.group == :admin
			Rack::MiniProfiler.authorize_request
		end
		I18n.locale = request.env['HTTP_ACCEPT_LANGUAGE']&.scan(/^[a-z]{2}/)&.map{|l| l.to_sym}&.filter{|l| I18n.available_locales.include? l}&.first.presence || I18n.default_locale
	end

	after_action do
		response.headers["Content-Language"] = I18n.locale.to_s
	end

	# Changes with every article, group, category and part list entry that is
	# edited, added or deleted, and with the language of the response.
	def catalog_version
		[Part, PartGroup, Category, PartListEntry].map { |model| model.all.cache_key_with_version } + [I18n.locale]
	end
	helper_method :catalog_version
	private :catalog_version

	def about
		render "/about"
	end

	# Dummy endpoint to just do nothing
	def token_refresh
		head :ok, content_type: "text/html"
	end
end
