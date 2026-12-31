# Boot-time selection. Never fall back to another identity provider.
module FtdbAuth
  MODE = ENV.fetch("FTDB_AUTH_MODE", "oauth")
  raise "Invalid FTDB_AUTH_MODE" unless %w[local oauth].include?(MODE)
  REQUIRED = ENV.fetch("FTDB_REQUIRE_LOGIN", MODE == "local" ? "true" : "false")
  raise "Invalid FTDB_REQUIRE_LOGIN" unless %w[true false].include?(REQUIRED)

  def self.local?
    MODE == "local"
  end

  def self.required?
    REQUIRED == "true"
  end

  def self.provider
    local? ? Local : OAuth
  end

  # Accept only paths on this site. Browsers treat "//host" and "/\host" as
  # another host. Login endpoints would lead straight back to the login.
  def self.return_path(target)
    return unless target.is_a?(String) && target.length <= 2000
    return unless target.match?(%r{\A/[!-~]*\z}) && !target.include?("\\")

    path = target[/\A[^?#]*/]
    return if path.match?(%r{/\.{0,2}/}) || path.match?(%r{\A/(login|logout|oauth2)(/|\z)})

    target
  end

  # The oauth2-proxy expects the destination in "rd".
  def self.login_url(target = nil)
    base, key = local? ? ["/login", :return_to] : ["/oauth2/sign_in", :rd]
    target = return_path(target)
    target && target != "/" ? "#{base}?#{{ key => target }.to_query}" : base
  end

  # Only page views can be repeated after the login. API clients keep the 401.
  def self.page_view?(request)
    request.get? && request.get_header("HTTP_ACCEPT").to_s.include?("text/html")
  end

  module Local
    def self.current(request)
      session = request.session
      return unless session[:local_id] && session[:version] && session[:expires].to_i > Time.current.to_i

      User.local_accounts.find_by(id: session[:local_id], disabled: false, session_version: session[:version])
    end

    def self.start(session, user)
      session[:local_id] = user.id
      session[:version] = user.session_version
      session[:expires] = 12.hours.from_now.to_i
    end
  end

  module OAuth
    def self.current(request)
      scheme, token = request.authorization.to_s.split(" ", 2)
      return unless scheme&.casecmp?("Bearer") && token.present?
      key = Rails.configuration.try(:jwt_public_key)
      return unless key
      payload = JWT.decode(token, key, true, algorithm: "RS256").first
      name = payload["preferred_username"]
      return unless name.is_a?(String) && name.present?
      roles = Array(payload.dig("resource_access", "ftdb4", "roles"))
      group = %i[admin editor user].find { |role| roles.include?(role.to_s) } || :user
      user = User.where(auth_provider: "oauth").create_with(group: group).find_or_create_by!(username: name)
      user.update!(group: group) if user.group != group
      user
    rescue JWT::DecodeError
      nil
    end
  end

  # Runs after the session middleware, before routing (including Active Storage).
  class Gate
    def initialize(app)
      @app = app
    end

    def call(env)
      request = ActionDispatch::Request.new(env)
      return @app.call(env) if request.path_info == "/up"
      if %w[/service-worker /service-worker.js].include?(request.path_info)
        return @app.call(env) unless FtdbAuth.local? || FtdbAuth.required?
        return [200, { "content-type" => "application/javascript", "cache-control" => "no-store" },
                [Rails.root.join("app/views/pwa/private-worker.js").read]] if request.get? || request.head?
      end
      # Hide the disabled feed even before the login redirect.
      if request.path_info.end_with?(".rss") && !Rails.configuration.x.rss_enabled
        return [404, { "cache-control" => "no-store" }, []]
      end
      if FtdbAuth.local? && Rails.env.production? && !request.ssl?
        return [403, { "content-type" => "text/plain" }, ["HTTPS required"]]
      end

      if FtdbAuth.local? || FtdbAuth.required?
        user = env["ftdb.user"] = FtdbAuth.provider.current(request)
        login = FtdbAuth.local? && request.path_info == "/login"
        if FtdbAuth.required? && !user && !login
          headers = { "cache-control" => "no-store" }
          if FtdbAuth.page_view?(request)
            return [303, headers.merge("location" => FtdbAuth.login_url(request.fullpath)), []]
          end
          return [401, headers, []]
        end
        status, headers, body = @app.call(env)
        headers["cache-control"] = "private, no-store"
        [status, headers, body]
      else
        @app.call(env)
      end
    end
  end
end
