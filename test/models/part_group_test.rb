# == Schema Information
#
# Table name: part_groups
#
#  id          :integer          not null, primary key
#  title       :string
#  weight      :float
#  remarks     :text
#  sfpartsid   :string
#  category_id :integer
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  length      :float
#  width       :float
#  height      :float
#
require "test_helper"

class PartGroupTest < ActiveSupport::TestCase
  # test "the truth" do
  #   assert true
  # end
end
