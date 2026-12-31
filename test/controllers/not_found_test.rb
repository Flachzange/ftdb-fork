require "test_helper"

class NotFoundTest < ActionDispatch::IntegrationTest
	test "empty catalog returns empty collections" do
		get categories_url(format: :json)
		assert_response :success
		assert_equal [], @response.parsed_body
		get parts_url(format: :json)
		assert_response :success
		assert_equal({"content" => [], "totalElements" => 0}, @response.parsed_body)
	end

	test "unknown parts are not found but known parts without entries are empty" do
		part = create_part
		%w[partlist contained attachments].each do |collection|
			get "/parts/#{part.id}/#{collection}.json"
			assert_response :success
			assert_equal [], @response.parsed_body
			get "/parts/#{part.id + 1}/#{collection}.json"
			assert_response :not_found
		end
	end

	test "part list pdf of a part without entries" do
		part = create_part
		box = Part.create!(part_group: part.part_group, color1: :red)
		PartListEntry.create!(part: box, item: part, amount: 1)
		get "/parts/#{part.id}/partlist.pdf"
		assert_response :not_found
		get "/parts/#{box.id}/partlist.pdf"
		assert_response :success
	end

	test "unknown history entries" do
		part = create_part
		get "/parts/#{part.id}/showhist/7"
		assert_response :not_found
		get "/parts/#{part.id}/partlisthist/7.json"
		assert_response :not_found
	end

	private

	def create_part
		Part.create!(part_group: PartGroup.create!(title: "Block", category: Category.create!(title: "Components")))
	end
end
