# == Schema Information
#
# Table name: part_lists
#
#  id         :integer          not null, primary key
#  part_id    :integer
#  item_id    :integer
#  amount     :integer
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
require "test_helper"

class PartListTest < ActiveSupport::TestCase
  # test "the truth" do
  #   assert true
  # end
end
