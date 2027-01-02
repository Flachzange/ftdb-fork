require "test_helper"

class StaleListsTest < ActionDispatch::IntegrationTest
	setup do
		@root = Category.create!(title: "Bauteile")
		@category = Category.create!(title: "Bausteine", parent: @root)
		@part = Part.create!(part_group: PartGroup.create!(title: "Baustein 30", category: @category), color1: :red)
		@kit = Part.create!(part_group: PartGroup.create!(title: "Kasten", category: @category))
		@entry = @kit.part_list.create!(item: @part, amount: 2)
	end

	# A list may only be reported as unchanged until the block changes something it shows.
	def assert_renewed(path, headers = {})
		get path, headers: headers
		assert_response :success
		etag = @response.headers["ETag"]
		get path, headers: headers.merge("If-None-Match" => etag)
		assert_response :not_modified
		yield
		get path, headers: headers.merge("If-None-Match" => etag)
		assert_response :success
		@response.body
	end

	test "the article list notices a new name of the group and a deleted article" do
		assert_includes assert_renewed("/parts.json") { @part.part_group.update!(title: "Winkelstein") }, "Winkelstein"
		other = Part.create!(part_group: @part.part_group, color1: :blue)
		Part.where(id: other.id).update_all(updated_at: 1.day.ago)
		assert_renewed("/parts.json") { other.destroy! }
	end

	test "the variants notice a new variant" do
		assert_renewed("/parts/#{@part.id}/variants.json") { Part.create!(part_group: @part.part_group, color1: :blue) }
		assert_equal 2, @response.parsed_body.size
	end

	test "part lists notice a new name and a new category of an article" do
		assert_includes assert_renewed("/parts/#{@kit.id}/partlist.json") { @part.part_group.update!(title: "Winkelstein") }, "Winkelstein"
		assert_includes assert_renewed("/parts/#{@part.id}/contained.json") { @kit.part_group.update!(title: "Großer Kasten") }, "Großer Kasten"
		assert_includes assert_renewed("/parts/#{@kit.id}/partlist.json") { @category.update!(title: "Steine") }, "Steine"
	end

	test "the popup notices a new variant and the language of the visitor" do
		assert_includes assert_renewed("/parts/#{@part.id}/overlay") { Part.create!(part_group: @part.part_group, color1: :blue) }, "blau"
		get "/parts/#{@part.id}/overlay", headers: {"Accept-Language" => "de"}
		get "/parts/#{@part.id}/overlay", headers: {"If-None-Match" => @response.headers["ETag"], "Accept-Language" => "en"}
		assert_response :success
	end

	test "the category list notices a deleted category" do
		unused = Category.create!(title: "Leer")
		Category.where(id: unused.id).update_all(updated_at: 1.day.ago)
		assert_renewed("/categories.json") { unused.destroy }
	end

	test "the full title of a category follows its parents" do
		store = Rails.cache
		Rails.cache = ActiveSupport::Cache::MemoryStore.new
		assert_equal "Bauteile / Bausteine", @category.full_title
		Category.find(@root.id).update!(title: "Teile")
		assert_equal "Teile / Bausteine", Category.find(@category.id).full_title
	ensure
		Rails.cache = store
	end
end
