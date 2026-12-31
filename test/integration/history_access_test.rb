require "test_helper"

class HistoryAccessTest < ActionDispatch::IntegrationTest
	setup do
		@key = OpenSSL::PKey::RSA.generate(2048)
		@old_key = Rails.configuration.try(:jwt_public_key)
		Rails.configuration.jwt_public_key = @key.public_key
		@part = Part.create!(part_group: PartGroup.create!(title: "Block", category: Category.create!(title: "Components")))
		@part.create_snapshot!
	end

	teardown { Rails.configuration.jwt_public_key = @old_key }

	def headers(role)
		claims = {"preferred_username" => role, "exp" => 5.minutes.from_now.to_i, "resource_access" => {"ftdb4" => {"roles" => [role]}}}
		{"Authorization" => "Bearer #{JWT.encode(claims, @key, "RS256")}"}
	end

	test "history is restricted to admins" do
		[{}, headers("user"), headers("editor")].each do |auth|
			get "/parts/#{@part.id}/showhist/0", headers: auth.merge("Accept" => "application/json")
			assert_response :unauthorized
			get "/parts/#{@part.id}/partlisthist/0.json", headers: auth
			assert_response :unauthorized
		end
	end

	test "admins can read the history" do
		get "/parts/#{@part.id}/showhist/0", headers: headers("admin")
		assert_response :success
		get "/parts/#{@part.id}/partlisthist/0.json", headers: headers("admin")
		assert_response :success
	end

	test "current parts stay public" do
		get part_path(@part)
		assert_response :success
	end
end
