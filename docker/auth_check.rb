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
  response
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
  check(guest, :get, "/up", 200)
  %w[/parts.json /parts.rss /parts/19160/partlist.pdf /api-docs /rails/active_storage/blobs/redirect/a/b].each do |path|
    check(guest, :get, path, 401, headers: { "Accept" => "application/json" })
  end
  check(guest, :post, "/login", [403, 422], params: { username: "admin1", password: password })
  login(owner, "ADMIN1", password)
  raise unless admin.reload.last_login_at
  raise unless check(owner, :get, "/", 200).body.include?("Benutzerverwaltung")
  image = JSON.parse(check(owner, :get, "/parts/19160.json", 200).body).fetch("image")
  headers = { "Accept" => "image/png" }
  check(guest, :get, image, 401, headers: headers)
  location = check(owner, :get, image, 302, headers: headers).location
  check(guest, :get, location, 401, headers: headers)
  check(owner, :get, location, 200, headers: headers)
  check(owner, :get, "/admin/users", 200)
  csrf = token(owner, "/admin/users/new")
  account = { username: "reader", email: "reader@example.test", group: "user", password: password, password_confirmation: password }
  check(owner, :post, "/admin/users", 303, params: { authenticity_token: csrf, user: account })
  reader = User.local_accounts.find_by!(username: "reader")
  check(owner, :patch, "/admin/users/#{admin.id}", 422, params: { authenticity_token: csrf, user: { disabled: "1" } })
  raise if admin.reload.disabled?
  login(guest, "reader", password)
  check(guest, :get, "/admin/users", 403)
  check(guest, :get, "/parts/19160/edit", 403)
  check(guest, :post, "/my_parts", [403, 422], as: :json, params: { my_part: { part_id: 19160, count: 1 } })
  check(guest, :post, "/my_parts", 200, as: :json, headers: { "X-CSRF-Token" => token(guest, "/") }, params: { my_part: { part_id: 19160, count: 1 } })
  check(owner, :get, "/admin/users/#{reader.id}/edit", 200)
  check(owner, :patch, "/admin/users/#{reader.id}", 303, params: { authenticity_token: csrf, user: { disabled: "1" } })
  check(guest, :get, "/", 303)
  login(guest, "reader", password, 401)
  check(owner, :patch, "/admin/users/#{reader.id}", 303, params: { authenticity_token: csrf, user: { disabled: "0", group: "editor" } })
  check(guest, :get, "/", 303)
  login(guest, "reader", password)
  check(guest, :get, "/parts/19160/edit", 200)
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
  puts "Private file delivery and administrator password reset OK"
  puts "Local authentication, CSRF, admin guard, roles, revocation and password change OK"
  raise ActiveRecord::Rollback
end
