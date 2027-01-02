require "test_helper"

class PartSnapshotRestoreTest < ActionDispatch::IntegrationTest
	setup do
		@key = OpenSSL::PKey::RSA.generate(2048)
		@old_key = Rails.configuration.try(:jwt_public_key)
		Rails.configuration.jwt_public_key = @key.public_key
		category = Category.create!(title: "Components")
		@old_group = PartGroup.create!(category: category, title: "Original", weight: 12, remarks: "Old")
		@current_group = PartGroup.create!(category: category, title: "Shared", weight: 35)
		@part = Part.create!(part_group: @old_group, remarks: "Before")
		@sibling = Part.create!(part_group: @current_group, color1: :red)
	end

	teardown { Rails.configuration.jwt_public_key = @old_key }

	def headers(role)
		claims = {"preferred_username" => role, "exp" => 5.minutes.from_now.to_i, "resource_access" => {"ftdb4" => {"roles" => [role]}}}
		{"Authorization" => "Bearer #{JWT.encode(claims, @key, "RS256")}"}
	end

	def move_part
		@part.create_snapshot!
		@part.update!(part_group: @current_group, remarks: "After")
	end

	def restore(role: "admin", idx: 0)
		delete "/parts/#{@part.id}/restore/#{idx}", headers: headers(role)
	end

	def assert_not_restored
		assert_redirected_to part_path(@part, accordion: "history")
		assert flash[:danger].present?
		assert_equal @current_group, @part.reload.part_group
		assert_equal "After", @part.remarks
	end

	test "recreates the deleted group and keeps the current group, siblings, inventory and part lists" do
		stock = MyPart.create!(user: User.create!(username: "owner", group: :user), part: @sibling, count: 7)
		kit = Part.create!(part_group: @current_group, color1: :green)
		entry = PartListEntry.create!(part: kit, item: @sibling, amount: 3)
		move_part
		original = @old_group.attributes.except("created_at", "updated_at")
		@old_group.destroy!
		records = [@current_group, @sibling, kit, stock, entry]
		unchanged = records.map { |record| record.reload.attributes }
		restore
		assert_redirected_to part_path(@part)
		assert_equal original, @part.reload.part_group.attributes.except("created_at", "updated_at")
		assert_equal "Before", @part.remarks
		assert_equal unchanged, records.map { |record| record.reload.attributes }
	end

	test "reuses the unchanged group and removes only the abandoned empty group" do
		@sibling.destroy!
		peer = Part.create!(part_group: @old_group, color1: :red)
		move_part
		original = @old_group.reload.attributes
		restore
		assert_equal @old_group.id, @part.reload.part_group_id
		assert_equal original, peer.reload.part_group.attributes
		assert_not PartGroup.exists?(@current_group.id)
	end

	test "does not overwrite later changes to the earlier group" do
		move_part
		@old_group.update!(weight: 99)
		restore
		assert_not_restored
		assert_equal 99, @old_group.reload.weight
	end

	test "restores the group values of an article without other variants" do
		@part.create_snapshot!
		patch "/parts/#{@part.id}", headers: headers("admin"), params: {part: {remarks: "After", part_group_attributes: {id: @old_group.id, title: "Renamed", weight: 99, remarks: "New"}}}
		assert_equal "Renamed", @old_group.reload.title
		restore
		assert_redirected_to part_path(@part)
		assert_equal ["Original", 12, "Old"], @old_group.reload.attributes.values_at("title", "weight", "remarks")
		assert_equal "Before", @part.reload.remarks
	end

	test "does not overwrite group values shared with other variants" do
		peer = Part.create!(part_group: @old_group, color1: :red)
		@part.create_snapshot!
		@part.update!(remarks: "After")
		@old_group.update!(title: "Renamed")
		restore
		assert flash[:danger].present?
		assert_equal "Renamed", peer.reload.part_group.title
		assert_equal "After", @part.reload.remarks
	end

	test "rejects a conflicting variant" do
		move_part
		replacement = Part.create!(part_group: @old_group)
		restore
		assert_not_restored
		assert_equal @old_group, replacement.reload.part_group
	end

	test "rolls back completely when a saved number now belongs to another part" do
		number = PartHistNumber.create!(part: @part, year: 1995, number: "12345")
		move_part
		@old_group.destroy!
		number.update!(part: @sibling)
		restore
		assert_not_restored
		assert_equal @sibling, number.reload.part
		assert_not PartGroup.exists?(@old_group.id)
	end

	test "restores owned records and links the first snapshot" do
		entry = PartListEntry.create!(part: @part, item: @sibling, amount: 2)
		@part.create_snapshot!
		entry.update!(amount: 5)
		get part_path(@part, accordion: "history"), headers: headers("admin")
		assert_select "a[href=?]", "/parts/#{@part.id}/showhist/0"
		get "/parts/#{@part.id}/showhist/0", headers: headers("admin")
		assert_select "a[href=?]", "/parts/#{@part.id}/restore/0"
		restore
		assert_equal 2, entry.reload.amount
		assert_equal @current_group, @sibling.reload.part_group
	end

	test "unknown snapshots are not found" do
		restore(idx: 3)
		assert_response :not_found
	end

	test "restore stays restricted to admins" do
		move_part
		restore(role: "editor")
		assert_response :unauthorized
		assert_equal @current_group, @part.reload.part_group
	end

	test "allows the same features with different names" do
		@part.update!(alternative_title: "Edition")
		move_part
		@part.update!(alternative_title: "Later")
		peer = Part.create!(part_group: @old_group)
		restore
		assert_equal @old_group, @part.reload.part_group
		assert_equal "Edition", @part.base_title
		assert_equal "Original", peer.reload.base_title
	end

	test "rejects a saved name that duplicates the group name" do
		@part.update!(alternative_title: @old_group.title)
		move_part
		Part.create!(part_group: @old_group)
		restore
		assert_not_restored
	end

	test "rejects a saved group name that duplicates an explicit name" do
		move_part
		Part.create!(part_group: @old_group, alternative_title: @old_group.title)
		restore
		assert_not_restored
	end

	test "clears later names when restoring snapshots without alternative_title" do
		snapshot = @part.create_snapshot!
		root = snapshot.snapshot_items.find_by!(item_type: "Part")
		root.update!(object: root.object.except("alternative_title"))
		@part.update!(alternative_title: "Later")
		restore
		assert_nil @part.reload.alternative_title
		assert_equal @old_group.title, @part.base_title
	end
end
