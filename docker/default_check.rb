# Settings of compose.yaml without overrides: login required, no API description.
require "action_dispatch/testing/integration"
raise if FtdbAuth.local? || !FtdbAuth.required? || Rails.configuration.x.api_docs_enabled || Rails.configuration.x.rss_enabled
User.transaction do
  http = ActionDispatch::Integration::Session.new(Rails.application)
  http.host! "ftdb.example.test"
  http.https!
  part = Part.first!
  get = lambda do |path, status, **headers|
    http.get path, headers: headers.transform_keys(&:to_s)
    raise "GET #{path} expected #{status}, got #{http.response.status}" unless http.response.status == status
    http.response
  end
  get.call("/up", 200)
  ["/", "/statistics", "/parts/#{part.id}", "/api-docs"].each do |path|
    location = get.call(path, 303, Accept: "text/html").location
    raise "No login redirect on #{path}" unless location.include?("/oauth2/sign_in")
  end
  ["/parts.json", "/categories.json", "/parts/#{part.id}.json", "/my_parts.json", "/api-docs/v1/swagger.yaml"].each do |path|
    raise "Content without login on #{path}" if get.call(path, 401, Accept: "application/json").body.present?
  end

  key = OpenSSL::PKey::RSA.generate(2048)
  Rails.configuration.jwt_public_key = key.public_key
  claims = { "preferred_username" => "default_check", "exp" => 5.minutes.from_now.to_i, "resource_access" => { "ftdb4" => { "roles" => ["user"] } } }
  signed = { Authorization: "Bearer #{JWT.encode(claims, key, "RS256")}" }
  get.call("/parts.json", 200, **signed)
  raise "Menu entry without API description" if get.call("/about", 200, **signed).body.include?("/api-docs")
  %w[/api-docs /api-docs/index.html /api-docs/v1/swagger.yaml].each { |path| get.call(path, 404, **signed) }
  puts "Login required and API description off by default OK"
  raise ActiveRecord::Rollback
end
