class ApplicationController < ActionController::Base
	include ApplicationHelper
	protect_from_forgery with: :exception, unless: -> { !FtdbAuth.local? && request.format.json? }

	before_action do
		@user = get_user
		if !FtdbAuth.local? && @user&.group == :admin
			Rack::MiniProfiler.authorize_request
		end
		I18n.locale = request.env['HTTP_ACCEPT_LANGUAGE']&.scan(/^[a-z]{2}/)&.map{|l| l.to_sym}&.filter{|l| I18n.available_locales.include? l}&.first.presence || I18n.default_locale
	end

	after_action do
		response.headers["Content-Language"] = I18n.locale.to_s
    if @user
      response.headers["Cache-Control"] = "private, no-store"
    elsif !FtdbAuth.local? && !FtdbAuth.required? && request.get? && request.format.json? &&
          %w[parts categories].include?(controller_name)
      response.headers["X-FTDB-Offline"] = "public"
    end
	end

	def about
		render "/about"
	end

	# Dummy endpoint to just do nothing
	def token_refresh
		head :ok, content_type: "text/html"
	end
end
