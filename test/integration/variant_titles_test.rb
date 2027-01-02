require "test_helper"

class VariantTitlesTest < ActionDispatch::IntegrationTest
	setup do
		key = OpenSSL::PKey::RSA.generate(2048)
		@old_key = Rails.configuration.try(:jwt_public_key)
		Rails.configuration.jwt_public_key = key.public_key
		claims = {"preferred_username" => "variant_editor", "exp" => 5.minutes.from_now.to_i, "resource_access" => {"ftdb4" => {"roles" => ["editor"]}}}
		@headers = {"Authorization" => "Bearer #{JWT.encode(claims, key, "RS256")}"}
		category = Category.create!(title: "Kits")
		@source = PartGroup.create!(category: category, title: "Original", remarks: "Source note")
		@target = PartGroup.create!(category: category, title: "Family", remarks: "Shared")
		@part = Part.create!(part_group: @source, remarks: "Personal")
	end

	teardown { Rails.configuration.jwt_public_key = @old_key }

	def move(copy: "1", target: @target.id)
		patch part_movegroup_path(@part), params: {part: {part_group_id: target, copy_remarks: copy}}, headers: @headers
	end

	test "article page shows the group description before the article description without headings" do
		get part_path(@part), headers: @headers
		assert_response :success
		assert_match(/formatMarkdown\('Source note'\).*formatMarkdown\('Personal'\)/m, response.body)
		assert_not_includes response.body, I18n.t("part.remarks")
		assert_not_includes response.body, I18n.t("part_group.remarks")
	end

	test "move keeps the name and puts the note of the removed group first" do
		other = Part.create!(part_group: @target)
		get part_movegroup_path(@part), headers: @headers
		assert_select "input[name='part[copy_remarks]']"
		move
		assert_redirected_to part_path(@part)
		assert_equal @target, @part.reload.part_group
		assert_equal "Original", @part.alternative_title
		assert_equal "Source note\n\nPersonal", @part.remarks
		assert_not PartGroup.exists?(@source.id)
		assert_equal "Family", other.reload.title
		assert_equal "Shared", @target.reload.remarks
		assert_equal 1, @part.snapshots.count
	end

	test "the select lists every variant group once and marks the current one" do
		{2011 => "Edition", 2015 => nil}.each do |year, name|
			Part.create!(part_group: @target, alternative_title: name, hist_numbers_attributes: [{number: "511932", year: year}])
		end
		Part.create!(part_group: @source, color1: :red)
		single = Part.create!(part_group: PartGroup.create!(category: @source.category, title: "Single"), color1: :blue)
		Part.create!(part_group: PartGroup.create!(category: Category.create!(title: "Other"), title: "Elsewhere"))
		get part_movegroup_path(@part), headers: @headers
		options = css_select("select[name='part[part_group_id]'] option")
		assert_equal [
			["Family", @target.id],
			["Original (aktuelle Gruppe)", @source.id],
			["Single", single.part_group_id],
			["Neue Variantengruppe", 0]
		], options.map { |option| [option.text, option["value"].to_i] }
		assert_equal [@source.id], options.select { |option| option["selected"] }.map { |option| option["value"].to_i }
	end

	test "move keeps explicit names and respects the opt-out" do
		@part.update!(alternative_title: "Edition")
		move(copy: "0")
		assert_equal @target, @part.reload.part_group
		assert_equal "Edition", @part.title
		assert_equal "Personal", @part.remarks
	end

	test "move does not duplicate a previously copied note" do
		@part.update!(remarks: "Personal\n\nSource note")
		move
		assert_equal @target, @part.reload.part_group
		assert_equal "Personal\n\nSource note", @part.remarks
	end

	test "move into a new group" do
		Part.create!(part_group: @source, color1: :red)
		move(target: 0)
		assert_redirected_to part_path(@part)
		assert_equal "Original(1)", @part.reload.part_group.title
		assert_equal "Original", @part.title
		assert PartGroup.exists?(@source.id)
	end

	test "a collision changes nothing" do
		Part.create!(part_group: @target, alternative_title: "Original")
		move
		assert_response :unprocessable_entity
		assert_equal @source, @part.reload.part_group
		assert_nil @part.alternative_title
		assert_equal "Personal", @part.remarks
		assert_equal "Source note", @source.reload.remarks
		assert_equal 0, @part.snapshots.count
	end

	test "the form keeps the chosen group and the cleared checkbox after an error" do
		Part.create!(part_group: @target, alternative_title: "Original")
		get part_movegroup_path(@part), headers: @headers
		assert_equal [%w[hidden 0], %w[checkbox 1]], css_select("input[name='part[copy_remarks]']").map { |input| [input["type"], input["value"]] }
		%w[0 1].each do |copy|
			move(copy: copy)
			assert_response :unprocessable_entity
			assert_equal copy == "1", css_select("#part_copy_remarks").first["checked"].present?
			assert_equal [@target.id], css_select("#part_part_group_id option[selected]").map { |option| option["value"].to_i }
		end
	end

	test "sorts by the displayed name" do
		other = Part.create!(part_group: @target)
		@part.update!(alternative_title: "Edition")
		get parts_url(format: :json), params: {sortBy: "base_title", size: 10, page: 1}
		assert_equal [@part.id, other.id], @response.parsed_body["content"].pluck("id")
	end

	test "search finds both names and the API keeps the group name" do
		@part.update!(alternative_title: "Edition")
		%w[Edition Original].each do |term|
			get parts_url(format: :json), params: {searchtext: term, searchcolums: ["part_group.title"].to_json}
			row = @response.parsed_body["content"].first
			assert_equal "Edition", row["base_title"]
			assert_equal "Original", row["part_group"]["title"]
		end
		get parts_url(format: :json), params: {filters: {"part_group.title" => "edit"}.to_json}
		assert_includes @response.parsed_body["content"].pluck("id"), @part.id
	end
end
