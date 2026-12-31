require "test_helper"

class LoginReturnTest < ActionDispatch::IntegrationTest
	HTML = {"Accept" => "text/html,application/xhtml+xml,*/*;q=0.8"}

	test "login link contains the current page and its query" do
		get "/about?a=1&b=x%26y", headers: HTML
		assert_response :success
		uri = URI.parse(css_select("#header a[href^='/oauth2/sign_in']").first["href"])
		assert_equal({"rd" => "/about?a=1&b=x%26y"}, Rack::Utils.parse_query(uri.query))
	end

	test "protected page redirects anonymous users to the login" do
		get edit_part_path(1), headers: HTML
		assert_response :see_other
		assert_equal "/oauth2/sign_in?rd=%2Fparts%2F1%2Fedit", URI.parse(response.location).request_uri
	end

	test "API and write requests keep the 401" do
		get edit_part_path(1), headers: {"Accept" => "application/json"}
		assert_response :unauthorized
		patch part_path(1), headers: HTML
		assert_response :unauthorized
	end

	test "signed-in users without permission keep the 401" do
		key = OpenSSL::PKey::RSA.generate(2048)
		old_key = Rails.configuration.try(:jwt_public_key)
		Rails.configuration.jwt_public_key = key.public_key
		claims = {"preferred_username" => "reader", "exp" => 5.minutes.from_now.to_i, "resource_access" => {"ftdb4" => {"roles" => ["user"]}}}
		get edit_part_path(1), headers: HTML.merge("Authorization" => "Bearer #{JWT.encode(claims, key, "RS256")}")
		assert_response :unauthorized
		assert User.exists?(username: "reader")
	ensure
		Rails.configuration.jwt_public_key = old_key
	end
end
