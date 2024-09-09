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
class PartHistNumber < ApplicationRecord
	belongs_to :part

	validates :number, presence: true
	validates :year, numericality: { only_integer: true, greater_than_or_equal_to: 1960, allow_nil: true }, presence: true
end
