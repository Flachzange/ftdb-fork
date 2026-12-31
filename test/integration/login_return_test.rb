require "test_helper"

class LoginReturnTest < ActionDispatch::IntegrationTest
	HTML = {"Accept" => "text/html,application/xhtml+xml,*/*;q=0.8"}

	test "login link contains the current page and its query" do
		get "/about?a=1&b=x%26y", headers: HTML
		assert_response :success
		uri = URI.parse(css_select("#header a[href^='/oauth2/sign_in']").first["href"])
		assert_equal({"rd" => "/about?a=1&b=x%26y"}, Rack::Utils.parse_query(uri.query))
	end
end
