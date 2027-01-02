require 'test_helper'

class CategoryTreeTest < ActiveSupport::TestCase
	test "all_categories loads the tree with one query" do
		root = Category.create!(title: "Root")
		second = Category.create!(title: "B", parent: root)
		first = Category.create!(title: "A", parent: root)
		leaf = Category.create!(title: "Leaf", parent: second)
		Category.create!(title: "Other")
		assert_queries_count(1) { assert_equal [root, first, second, leaf], root.all_categories }
		deeper = Category.create!(title: "Deeper", parent: leaf)
		assert_equal [leaf, deeper], leaf.all_categories
	end
end
