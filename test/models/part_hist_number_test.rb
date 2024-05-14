# == Schema Information
#
# Table name: part_hist_numbers
#
#  id         :integer          not null, primary key
#  part_id    :integer
#  year       :integer
#  number     :string
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
require "test_helper"

class PartHistNumberTest < ActiveSupport::TestCase
  # test "the truth" do
  #   assert true
  # end
end
