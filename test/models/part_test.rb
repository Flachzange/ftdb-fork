# == Schema Information
#
# Table name: parts
#
#  id                 :integer          not null, primary key
#  part_group_id      :integer
#  year               :integer
#  color1             :integer
#  color2             :integer
#  language           :integer
#  remarks            :text
#  current_number     :string
#  sfpartsid          :string
#  ftdb30TicketNumber :integer
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  image_id           :integer
#  color3             :integer
#  bio                :boolean          default(FALSE)
#
require "test_helper"

class PartTest < ActiveSupport::TestCase
  # test "the truth" do
  #   assert true
  # end
end
