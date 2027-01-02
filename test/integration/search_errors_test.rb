require "test_helper"

class SearchErrorsTest < ActionDispatch::IntegrationTest
	setup do
		@category = Category.create!(title: "Bausteine")
		@part = Part.create!(part_group: PartGroup.create!(title: "Baustein 30", category: @category))
	end

	def ids(params)
		get "/parts.json", params: params
		assert_response :success
		@response.parsed_body["content"].map { |part| part["id"] }
	end

	test "an excluded word keeps articles with empty fields" do
		red = Part.create!(part_group: @part.part_group, color1: :red, remarks: "mit Bohrung")
		assert_equal [@part.id], ids(searchtext: "-Bohrung")
		assert_equal [@part.id], ids(searchtext: "-#{I18n.t("red", scope: "colors", locale: :en)}")
		assert_equal [@part.id, red.id], ids(searchtext: "-Winkel")
		assert_empty ids(searchtext: "-baustein")
	end

	test "an excluded number applies to all numbers of an article" do
		numbered = Part.create!(part_group: @part.part_group, hist_numbers_attributes: [{number: "31003", year: 1996}, {number: "32879", year: 2000}])
		assert_equal [@part.id], ids(searchtext: "-31003")
		assert_equal [@part.id, numbered.id], ids(searchtext: "-99999")
	end

	test "the list can be sorted by every column of the table" do
		%w[id remarks year changedate current_number bio language model_count base_title price price.base_price
			part_group.title part_group.remarks part_group.weight part_group.length part_group.width part_group.height
			part_group.category.id part_group.category.title].each do |field|
			assert_equal [@part.id], ids(sortBy: field, size: 5, page: 1), field
		end
		assert_equal [@part.id], ids(sortBy: "amount")
		assert_equal [@part.id], ids(sortBy: "")
	end

	test "sorting by category uses its name" do
		first = Part.create!(part_group: PartGroup.create!(title: "Achse", category: Category.create!(title: "Achsen")))
		assert_equal [first.id, @part.id], ids(sortBy: "part_group.category.title", sortAsc: "true")
		assert_equal [@part.id, first.id], ids(sortBy: "part_group.category.title", sortAsc: "false")
	end

	test "invalid parameters are rejected" do
		[{sortBy: "unknown"}, {sortBy: "id desc"}, {sortBy: ["id"]}, {sortAsc: ["true"]}, {filters: "{"}, {filters: "[1]"}, {filters: "5"},
			{filters: {colors: ["red"]}.to_json}, {filters: {colors: "red"}}, {searchtext: ["a"]}, {searchtext: {a: "b"}},
			{changedateFrom: "yesterday-ish"}, {size: {a: 1}}].each do |params|
			get "/parts.json", params: params
			assert_response :bad_request, params.inspect
		end
		assert_empty ids(filters: {colors: 5}.to_json)
		assert_empty ids(filters: {language: "xx"}.to_json)
	end

	test "invalid pages are rejected" do
		["0", "-1", "abc", "99999999999999999999999"].each do |page|
			get "/parts.json", params: {page: page, size: 10}
			assert_response :bad_request, page
		end
		get "/parts.json", params: {size: "99999999999999999999999", page: 1}
		assert_response :bad_request
		assert_empty ids(page: 1000, size: 10)
	end

	test "unknown old addresses are not found" do
		%w[/details.php?id=unknown /details.php /ArticleVariant.aspx?ArticleVariantId=unknown /ft-article/999999 /ft-article/abc
			/binary/unknown /categories.php?id=unknown /categories.php /parts/partlistFtdb30TicketNumber/999999.json].each do |path|
			get path
			assert_response :not_found, path
		end
	end

	test "old addresses still lead to their target" do
		@part.update!(ftdb30TicketNumber: 4711, sfpartsid: "part-1")
		@category.update!(sfpartsid: "category-1")
		@part.attachments.create!(title: "Extern", link: "https://example.test/a.pdf", ftdb30TicketNumber: "1")
		@part.attachments.create!(title: "Datei", ftdb30TicketNumber: "2", file: {io: StringIO.new("%PDF-1.4"), filename: "a.pdf", content_type: "application/pdf"})
		%w[/details.php?id=part-1 /ArticleVariant.aspx?ArticleVariantId=part-1 /ft-article/4711 /categories.php?id=category-1
			/parts/partlistFtdb30TicketNumber/4711.json].each do |path|
			get path
			assert_response :success, path
		end
		get "/binary/1"
		assert_redirected_to "https://example.test/a.pdf"
		get "/binary/2"
		assert_response :redirect
		assert_includes @response.location, "/rails/active_storage/"
	end
end
