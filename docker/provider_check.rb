# Synthetic integration tests. No external OAuth infrastructure or network.
require "action_dispatch/testing/integration"
raise if FtdbAuth.required?
# Exercise configuration combinations independently of the booted provider.
html = ->(_) { [200, { "content-type" => "text/html; charset=utf-8" }, []] }
%w[true false].product(%w[report enforce off]).each do |flag, mode|
  cfg = { "FTDB_SECURITY_HEADERS" => flag, "FTDB_CSP_MODE" => mode }
  headers = FtdbSecurityHeaders.new(html, cfg).call({})[1]
  raise unless headers.key?("permissions-policy") == (flag == "true")
  raise unless headers.key?("content-security-policy") == (flag == "true" && mode == "enforce")
  raise unless headers.key?("content-security-policy-report-only") == (flag == "true" && mode == "report")
end
%w[FTDB_SECURITY_HEADERS FTDB_CSP_MODE].each do |key|
  begin
    FtdbSecurityHeaders.new(html, { key => "invalid" })
    raise "Invalid setting accepted"
  rescue ArgumentError => error
    raise unless error.message.include?(key)
  end
end
User.transaction do
  http = ActionDispatch::Integration::Session.new(Rails.application)
  http.host! "ftdb.example.test"
  http.https!
  http.get "/parts.json"
  raise unless http.response.status == 200
  raise "Unexpected header default" unless (http.response.headers["referrer-policy"] == "same-origin") == FtdbAuth.local?
  raise unless (http.response.headers["X-FTDB-Offline"] == "public") == !FtdbAuth.local?
  http.get "/parts.rss"
  raise unless http.response.status == 404
  docs = Rails.configuration.x.api_docs_enabled
  http.get "/api-docs/v1/swagger.yaml"
  raise "Unexpected API description" unless http.response.status == (docs ? 200 : 404)
  http.get "/about"
  raise "Unexpected API menu entry" unless http.response.body.include?('href="/api-docs"') == docs
  puts "API description and menu entry OK enabled=#{docs}"
  http.get "/service-worker.js"
  raise unless http.response.status == 200
  raise unless http.response.body.include?("X-FTDB-Offline") == !FtdbAuth.local?
  private_account = User.local_accounts.create!(username: "identity", group: :admin,
    email: "test@example.test", password: SecureRandom.hex(16))
  if FtdbAuth.local?
    http.get "/my_parts.json"
    raise unless http.response.status == 401
    http.get "/parts/19160/showhist/0.json"
    raise unless http.response.status == 401
    http.get "/admin/users"
    raise unless http.response.status == 303 && http.response.location.end_with?("/login?return_to=%2Fadmin%2Fusers")
    puts "Optional local login and public catalog OK"
  else
    key = OpenSSL::PKey::RSA.generate(2048)
    Rails.configuration.jwt_public_key = key.public_key
    claims = { "preferred_username" => "identity", "exp" => 5.minutes.from_now.to_i }
    %w[user editor admin user].each do |role|
      claims["resource_access"] = { "ftdb4" => { "roles" => [role] } }
      token = JWT.encode(claims, key, "RS256")
      http.get "/parts/19160/edit", headers: { "Authorization" => "Bearer #{token}" }
      raise "Role #{role} status #{http.response.status}" unless http.response.status == (role == "user" ? 401 : 200)
      raise if http.response.body.include?(token)
      http.get "/parts.json", headers: { "Authorization" => "Bearer #{token}" }
      raise unless http.response.status == 200 && http.response.headers["X-FTDB-Offline"].nil?
      raise unless User.find_by!(username: "identity", auth_provider: "oauth").group.to_s == role
    end
    raise unless private_account.reload.group == :admin
    http.get "/parts/19160/edit", headers: { "Authorization" => "Bearer #{JWT.encode(claims.merge("exp" => 1), key, "RS256")}" }
    raise unless http.response.status == 303 && http.response.location.end_with?("/oauth2/sign_in?rd=%2Fparts%2F19160%2Fedit")
    http.get "/login"
    raise unless http.response.status == 404
    puts "OAuth default, signed role changes, expiry and provider isolation OK"
  end
  raise ActiveRecord::Rollback
end
