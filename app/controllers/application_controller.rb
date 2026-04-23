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

	def about
		render "/about"
	end

	# Dummy endpoint to just do nothing
	def token_refresh
		head :ok, content_type: "text/html"
	end

	def logs
		if @user&.group == :admin
			if Rails.env == "production"
				@logs = `tail -n 100 log/production.log`
			else
				@logs = `tail -n 100 log/development.log`
			end
			render "/logs"
		end
	end
end
