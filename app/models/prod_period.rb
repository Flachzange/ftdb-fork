# == Schema Information
#
# Table name: prod_periods
#
#  id         :integer          not null, primary key
#  part_id    :integer
#  from       :integer
#  until      :integer
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
class ProdPeriod < ApplicationRecord
	belongs_to :part, :touch => true

	validates :from, numericality: { only_integer: true, greater_than_or_equal_to: 1960, allow_nil: false }, presence: true, uniqueness: { scope: :part_id }
	validates :until, numericality: { only_integer: true, greater_than_or_equal_to: :from, allow_nil: true }, presence: false
end
