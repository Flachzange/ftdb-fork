require "test_helper"

class HistoryOutputTest < ActionView::TestCase
	tests ApplicationHelper

	test "comparing attachments does not write to the server log" do
		part = Part.create!(part_group: PartGroup.create!(title: "Baustein", category: Category.create!(title: "Bausteine")))
		attachment = part.attachments.create!(title: "Alt", link: "https://example.test/a.pdf")
		before = part.reload.create_snapshot!
		attachment.update!(title: "Neu")
		after = part.reload.create_snapshot!
		changes = nil
		assert_output("") { changes = format_diff(before, after) }
		assert_includes changes, {field: :attachment, old: "Alt", new: "Neu"}
	end
end
