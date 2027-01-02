require "test_helper"

class DataQualityPagesTest < ActionDispatch::IntegrationTest
	setup do
		editor = User.create!(username: "editor", group: :editor)
		ApplicationController.class_eval do
			alias_method :original_get_user, :get_user
			define_method(:get_user) { editor }
		end
		@category = Category.create!(title: "Einzelteile")
		@part = Part.create!(part_group: PartGroup.create!(title: "Stein 000", category: @category))
		(1..100).each { |number| Part.create!(part_group: @part.part_group, alternative_title: format("Stein %03d", number), color1: Part::COLORS[number % 16], year: 1970 + number / 16) }
	end

	teardown do
		ApplicationController.class_eval do
			alias_method :get_user, :original_get_user
			remove_method :original_get_user
		end
	end

	def titles(query = {})
		get "/data_quality/without_image", params: query
		assert_response :success
		css_select("tbody tr td:first-child").map(&:text)
	end

	test "long lists are split into pages that keep the category" do
		assert_equal (0..99).map { |number| format("Stein %03d", number) }, titles(category: @category.id)
		assert_select "a[rel=prev]", 0
		target = css_select("a[rel=next]").first["href"]
		assert_includes target, "category=#{@category.id}"
		get target
		assert_equal ["Stein 100"], css_select("tbody tr td:first-child").map(&:text)
		assert_select "a[rel=prev]"
		assert_select "a[rel=next]", 0
	end

	test "pages that do not exist lead to the nearest one" do
		assert_equal ["Stein 100"], titles(page: "99")
		["0", "-3", "abc", ["2"]].each { |page| assert_equal 100, titles(page: page).size }
	end
end
