require "test_helper"

class MyPartsTest < ActionDispatch::IntegrationTest
	setup do
		key = OpenSSL::PKey::RSA.generate(2048)
		@old_key = Rails.configuration.try(:jwt_public_key)
		Rails.configuration.jwt_public_key = key.public_key
		claims = {"preferred_username" => "collector", "exp" => 5.minutes.from_now.to_i}
		@headers = {"Authorization" => "Bearer #{JWT.encode(claims, key, "RS256")}"}
		group = PartGroup.create!(title: "Baustein 30", category: Category.create!(title: "Einzelteile"))
		@part = Part.create!(part_group: group, prod_periods_attributes: [{from: 1970, until: 1980}])
	end

	teardown { Rails.configuration.jwt_public_key = @old_key }

	test "guests are rejected on the data of the own parts" do
		assert_no_difference "MyPart.count" do
			post my_parts_path, params: {my_part: {part_id: @part.id, count: 1}}, as: :json
		end
		assert_response :unauthorized
		%w[/my_parts.json /my_parts/single_parts /my_parts.pdf].each do |path|
			get path
			assert_response :unauthorized
		end
		get my_parts_path
		assert_response :success
	end

	test "users save and load their own parts" do
		post my_parts_path, params: {my_part: {part_id: @part.id, count: 2}}, headers: @headers, as: :json
		assert_response :success
		get my_parts_path(format: :json), headers: @headers
		assert_equal [[@part.id, 2, [{"from" => 1970, "until" => 1980}]]], @response.parsed_body.map { |part| [part["id"], part["my_part"]["count"], part["prod_periods"]] }
	end
end
