# In-process HTTPS requests against the isolated CI database, never the source.
require "action_dispatch/testing/integration"
raise unless FtdbAuth.local? && FtdbAuth.required? && Rails.env.production?
def client
  session = ActionDispatch::Integration::Session.new(Rails.application)
  session.host! "ftdb.example.test"
  session.https!
  session
end

def check(http, verb, path, status, **args)
  http.public_send(verb, path, **args)
  response = http.response
  raise "#{verb} #{path} expected #{status}, got #{response.status}" unless Array(status).include?(response.status)
  unless response.headers["referrer-policy"] == "same-origin" &&
         response.headers["permissions-policy"] == "camera=(), microphone=(), geolocation=()" &&
         response.headers["x-content-type-options"] == "nosniff" &&
         %w[SAMEORIGIN DENY].include?(response.headers["x-frame-options"])
    raise "Missing security headers on #{path}"
  end
  html = response.media_type == "text/html"
  mode = ENV.fetch("FTDB_CSP_MODE", "report")
  %w[content-security-policy content-security-policy-report-only].zip(%w[enforce report]).each do |key, value|
    raise "Unexpected #{key} on #{path}" unless response.headers[key].present? == (html && mode == value)
  end
  response
end

def save_page(name, response)
  keys = %w[content-security-policy content-security-policy-report-only permissions-policy referrer-policy x-frame-options x-content-type-options]
  headers = keys.to_h { |key| [key, response.headers[key]] }.compact
  Rails.root.join("storage/menu-#{name}.json").write(headers.to_json)
  Rails.root.join("storage/menu-#{name}.html").write(response.body)
end

def token(http, path)
  html = check(http, :get, path, 200).body
  Nokogiri::HTML(html).at_css('meta[name="csrf-token"]')["content"]
end

def login(http, name, password, status = 303)
  check(http, :post, "/login", status, params: {
    username: name, password: password, authenticity_token: token(http, "/login")
  })
end

User.transaction do
  password = SecureRandom.hex(16)
  admin = User.local_accounts.create!(username: "admin1", email: "admin@example.test", group: :admin, password: password)
  User.create!(username: "admin1", group: :user)
  owner = client
  guest = client
  check(guest, :get, "/", 303)
  raise unless check(guest, :get, "/parts/19160/edit", 303).location.end_with?("/login?return_to=%2Fparts%2F19160%2Fedit")
  check(guest, :get, "/up", 200)
  # Cover every application route with an anonymous request. No real network.
  covered = []
  Rails.application.routes.routes.each do |route|
    controller = route.defaults[:controller].to_s
    next unless %w[parts categories kits statistics data_quality my_kits my_parts application sessions admin/users passwords rails/pwa].include?(controller)
    path = route.path.spec.to_s.sub("(.:format)", "").gsub(/:[a-z_]+/, "1")
    next if %w[/login /service-worker].include?(path)
    check(guest, route.verb.downcase.to_sym, path, 401, headers: { "Accept" => "application/json" })
    covered << controller
  end
  raise unless (%w[parts categories kits statistics data_quality my_kits my_parts application sessions admin/users passwords rails/pwa] - covered).empty?
  puts "Anonymous application routes checked: #{covered.size}"
  raise unless check(guest, :get, "/login", 200, headers: { "Accept-Language" => "de" }).body.include?("Anmelden")
  save_page("login", guest.response) if ENV["FTDB_MENU_CHECK"] == "1"
  rss = ENV["FTDB_RSS_ENABLED"] == "true"
  check(guest, :get, "/parts.rss", rss ? 401 : 404, headers: { "Accept" => "application/rss+xml" })
  %w[/parts.json /parts/19160/partlist.pdf /api-docs /rails/active_storage/blobs/redirect/a/b].each do |path|
    check(guest, :get, path, 401, headers: { "Accept" => "application/json" })
  end
  raise unless check(guest, :get, "/login", 200, headers: { "Accept-Language" => "en" }).body.include?("Sign in to FTDB")
  rejected = check(guest, :post, "/login", 303, params: { username: "admin1", password: password, return_to: "/about" })
  raise unless rejected.location.end_with?("/login?return_to=%2Fabout")
  check(guest, :get, "/parts.json", 401, headers: { "Accept" => "application/json" })
  signed_in = login(owner, "ADMIN1", password)
  cookie = Array(signed_in.headers["set-cookie"]).flat_map(&:lines).find { |line| line.start_with?("_ftdb_local=") }
  flags = cookie.to_s.strip.downcase.split(/;\s*/).drop(1)
  raise "Session cookie flags missing" unless %w[secure httponly samesite=lax].all? { |flag| flags.include?(flag) }
  private_page = check(owner, :get, "/admin/users", 200)
  raise "Private page must not be cached" unless private_page.headers["cache-control"].split(/,\s*/).include?("no-store")
  raise "Unexpected frame policy" unless %w[SAMEORIGIN DENY].include?(private_page.headers["x-frame-options"])
  raise "Missing nosniff" unless private_page.headers["x-content-type-options"] == "nosniff"
  puts "Session cookie, private cache and security headers OK"
  raise unless admin.reload.last_login_at
  raise unless check(owner, :get, "/", 200, headers: { "Accept-Language" => "de" }).body.include?("Benutzerverwaltung")
  docs = Rails.configuration.x.api_docs_enabled
  check(owner, :get, "/api-docs/v1/swagger.yaml", docs ? 200 : 404)
  raise unless check(owner, :get, "/about", 200).body.include?('href="/api-docs"') == docs
  check(owner, :get, "/data_quality", 200)
  check(owner, :get, "/data_quality/without_image", 200)
  check(owner, :get, "/parts/19160/showhist/0.json", 200)
  check(owner, :get, "/parts/19160/partlisthist/0.json", 200)
  check(owner, :get, "/parts/19160/showhist/invalid.json", 404)
  raise unless check(owner, :get, "/parts/19160", 200).body.include?("Importierte Historie")
  image = JSON.parse(check(owner, :get, "/parts/19160.json", 200).body).fetch("image")
  headers = { "Accept" => "image/png" }
  check(guest, :get, image, 401, headers: headers)
  location = check(owner, :get, image, 302, headers: headers).location
  check(guest, :get, location, 401, headers: headers)
  check(owner, :get, location, 200, headers: headers)
  raise unless check(owner, :get, "/admin/users", 200, headers: { "Accept-Language" => "en" }).body.include?("User management")
  ui = JSON.parse(Rails.root.join("app/javascript/translations.json").read)
  %w[de en].each do |lang|
    raise unless I18n.t(:local_auth, locale: lang).stringify_keys == ui.fetch(lang).fetch("local_auth")
  end
  puts "German and English account translations OK"
  if ENV["FTDB_MENU_CHECK"] == "1"
    { "new" => "/admin/users/new", "list" => "/admin/users", "catalog" => "/" }.each do |name, path|
      save_page(name, check(owner, :get, path, 200))
    end
  end
  pdf = check(owner, :get, "/parts/19160/partlist.pdf", 200)
  raise "Expected PDF" unless pdf.body.start_with?("%PDF-")
  puts "Security headers on HTML, API, PDF, files and auth responses OK"
  csrf = token(owner, "/admin/users/new")
  account = { username: "reader", email: "reader@example.test", group: "user", password: password, password_confirmation: password }
  check(owner, :post, "/admin/users", 303, params: { authenticity_token: csrf, user: account })
  reader = User.local_accounts.find_by!(username: "reader")
  check(owner, :patch, "/admin/users/#{admin.id}", 422, params: { authenticity_token: csrf, user: { disabled: "1" } })
  raise if admin.reload.disabled?
  login(guest, "reader", password)
  check(guest, :get, "/admin/users", 403)
  check(guest, :get, "/data_quality", 403)
  check(guest, :get, "/data_quality/without_image", 403)
  check(guest, :get, "/parts/19160/showhist/0.json", 403)
  check(guest, :get, "/parts/19160/partlisthist/0.json", 403)
  raise if check(guest, :get, "/parts/19160", 200).body.include?("Importierte Historie")
  check(guest, :get, "/categories/3/edit", 403)
  check(guest, :get, "/parts.rss", rss ? 200 : 404)
  check(owner, :get, "/parts?format=rss", rss ? 200 : 404)
  check(guest, :get, "/parts", rss ? 200 : 404, headers: { "Accept" => "application/rss+xml" })
  html = Nokogiri::HTML(check(guest, :get, "/", 200).body)
  raise unless html.css('link[type="application/rss+xml"]').any? == rss
  raise unless html.css('a[href$="/parts.rss"]').any? == rss
  puts "RSS private mode, access checks and links OK enabled=#{rss}"
  headers = { "X-CSRF-Token" => token(guest, "/") }
  check(guest, :delete, "/parts/19160/restore/0", 403, headers: headers)
  check(guest, :post, "/rails/active_storage/direct_uploads", 403, headers: headers)
  check(guest, :patch, "/parts/19160", 403, headers: headers, as: :json, params: { part: { year: 2001 } })
  check(guest, :get, "/parts/19160/edit", 403)
  check(guest, :post, "/my_parts", [403, 422], as: :json, params: { my_part: { part_id: 19160, count: 1 } })
  check(guest, :post, "/my_parts", 200, as: :json, headers: { "X-CSRF-Token" => token(guest, "/") }, params: { my_part: { part_id: 19160, count: 1 } })
  admin.my_parts.create!(part_id: 19160, count: 7, comment: "owner-private")
  check(guest, :post, "/my_parts", 200, as: :json, headers: headers,
    params: { my_part: { part_id: 19160, count: 2, user_id: admin.id, comment: "reader-private" } })
  if ENV["FTDB_MENU_CHECK"] == "1"
    save_page("article", check(owner, :get, "/parts/19161", 200))
  end
  raise unless admin.my_parts.find_by!(part_id: 19160).count == 7
  raise unless reader.my_parts.find_by!(part_id: 19160).count == 2
  count = MyPart.count
  ["/my_parts.json", "/parts.json?include_my_parts=1"].each do |url|
    mine = check(guest, :get, url, 200).body
    theirs = check(owner, :get, url, 200).body
    raise unless mine.include?("reader-private") && !mine.include?("owner-private")
    raise unless theirs.include?("owner-private") && !theirs.include?("reader-private")
  end
  raise unless MyPart.count == count
  puts "Personal inventory isolation and read-only component calculation OK"
  check(owner, :get, "/admin/users/#{reader.id}/edit", 200)
  check(owner, :patch, "/admin/users/#{reader.id}", 303, params: { authenticity_token: csrf, user: { disabled: "1" } })
  check(guest, :get, "/", 303)
  login(guest, "reader", password, 401)
  check(owner, :patch, "/admin/users/#{reader.id}", 303, params: { authenticity_token: csrf, user: { disabled: "0", group: "editor" } })
  check(guest, :get, "/", 303)
  login(guest, "reader", password)
  check(guest, :get, "/parts/19160/edit", 200)
  check(guest, :get, "/parts/19160/showhist/0.json", 403)
  check(guest, :get, "/admin/users", 403)
  check(guest, :delete, "/parts/19160/restore/0", 403, headers: { "X-CSRF-Token" => token(guest, "/") })
  replacement = SecureRandom.hex(16)
  check(guest, :patch, "/password", 303, params: { authenticity_token: token(guest, "/password/edit"),
    current_password: password, password: replacement, password_confirmation: replacement })
  check(guest, :get, "/", 303)
  login(guest, "reader", replacement)
  check(guest, :delete, "/logout", 303, params: { authenticity_token: token(guest, "/") })
  check(guest, :get, "/", 303)
  login(guest, "reader", replacement)
  new_secret = SecureRandom.hex(16)
  check(owner, :patch, "/admin/users/#{reader.id}", 303, params: { authenticity_token: csrf,
    user: { password: new_secret, password_confirmation: new_secret } })
  check(guest, :get, "/", 303)
  login(guest, "reader", new_secret)
  raise unless reader.reload.authenticate(new_secret) && !reader.authenticate(replacement)
  check(owner, :patch, "/admin/users/#{reader.id}", 303, params: { authenticity_token: csrf, user: { group: "user" } })
  check(guest, :get, "/", 303)
  raise if FtdbAuth::Local.current(Struct.new(:session).new({ local_id: admin.id, version: admin.session_version, expires: 1 }))
  puts "Private file delivery and administrator password reset OK"
  puts "Local authentication, CSRF, admin guard, roles, revocation and password change OK"
  # Use a distinct test IP and the valid synthetic account in this isolated process.
  10.times do
    limited = client
    limited.remote_addr = "192.0.2.17"
    login(limited, "admin1", password)
  end
  limited = client
  limited.remote_addr = "192.0.2.17"
  login(limited, "admin1", password, 429)
  puts "Local login rate limit OK"
  raise ActiveRecord::Rollback
end
