require "test_helper"

class PartsControllerTest < ActionDispatch::IntegrationTest
	test "get index filter" do
		cat = Category.create!({title: "Testcategory"})
		pg = PartGroup.create!({title: "Baustein 30", category: cat})
		Part.create!({part_group: pg, color1: :grey, hist_numbers_attributes: [{number: "31003", year: 1996}]})
		Part.create!({part_group: pg, color1: :black, hist_numbers_attributes: [{number: "32879", year: 1989}]})

		# filter: color
		get parts_url, params: {filters: {colors: "black"}.to_json, searchcolums: ["colors", "current_number", "part_group.title"]}, as: :json
		assert_response :success
		assert_equal "application/json", @response.media_type
		body = JSON.parse(@response.body)
		assert_equal 1, body["content"].size
		assert_equal "Baustein 30", body["content"][0]["part_group"]["title"]
		assert_equal "black", body["content"][0]["color1"]

		# filter: current_number
		get parts_url, params: {filters: {current_number: "31003"}.to_json, searchcolums: ["colors", "current_number", "part_group.title"]}, as: :json
		assert_response :success
		body = JSON.parse(@response.body)
		assert_equal 1, body["content"].size
		assert_equal "Baustein 30", body["content"][0]["part_group"]["title"]
		assert_equal "grey", body["content"][0]["color1"]
	end

	test "get index all" do
		Part.destroy_all
		cat = Category.create!({title: "Testcategory"})
		Part.create!({part_group_attributes: {title: "Baustein 30", category: cat}, color1: :grey, hist_numbers_attributes: [{number: "31003", year: 1996}]})
		Part.create!({part_group_attributes: {title: "Start 100", category: cat}, hist_numbers_attributes: [{number: "30141", year: 1981}]})

		get parts_url, as: :json
		assert_response :success
		assert_equal "application/json", @response.media_type
		body = JSON.parse(@response.body)
		assert_equal 2, body["content"].size
	end

	test "get index all paged" do
		Part.destroy_all
		cat = Category.create!({title: "Testcategory"})
		Part.create!({part_group_attributes: {title: "Baustein 30", category: cat}, color1: :grey, hist_numbers_attributes: [{number: "31003", year: 1996}]})
		Part.create!({part_group_attributes: {title: "Start 100", category: cat}, hist_numbers_attributes: [{number: "30141", year: 1981}]})

		get parts_url, params: {size: 1, page: 1}, as: :json
		assert_response :success
		assert_equal "application/json", @response.media_type
		body = JSON.parse(@response.body)
		assert_equal 1, body["content"].size
		assert_equal 2, body["totalElements"]
	end

	test "get index search" do
		cat = Category.create!({title: "Testcategory"})
		Part.create!({part_group_attributes: {title: "Baustein 30", category: cat}, color1: :grey, hist_numbers_attributes: [{number: "31003", year: 1996}]})
		Part.create!({part_group_attributes: {title: "Start 100", category: cat}, hist_numbers_attributes: [{number: "30141", year: 1981}]})

		get parts_url, params: {searchtext: "Baustein", searchcolums: ["colors", "current_number", "part_group.title"]}, as: :json
		assert_response :success
		assert_equal "application/json", @response.media_type
		body = JSON.parse(@response.body)
		assert_equal 1, body["content"].size
		assert_equal "Baustein 30", body["content"][0]["part_group"]["title"]
	end

	test "get index sort" do
		Part.destroy_all
		cat = Category.create!({title: "Testcategory"})
		Part.create!({part_group_attributes: {title: "Baustein 30", category: cat}, color1: :grey, hist_numbers_attributes: [{number: "31003", year: 1996}]})
		Part.create!({part_group_attributes: {title: "Start 100", category: cat}, hist_numbers_attributes: [{number: "30141", year: 1981}]})

		get parts_url, params: {sortBy: "current_number", sortAsc: "true"}, as: :json
		assert_response :success
		assert_equal "application/json", @response.media_type
		body = JSON.parse(@response.body)
		assert_equal 2, body["content"].size
		assert_equal "Start 100", body["content"][0]["part_group"]["title"]
		assert_equal "Baustein 30", body["content"][1]["part_group"]["title"]

		get parts_url, params: {sortBy: "current_number", sortAsc: "false"}, as: :json
		assert_response :success
		assert_equal "application/json", @response.media_type
		body = JSON.parse(@response.body)
		assert_equal 2, body["content"].size
		assert_equal "Baustein 30", body["content"][0]["part_group"]["title"]
		assert_equal "Start 100", body["content"][1]["part_group"]["title"]
	end
end
