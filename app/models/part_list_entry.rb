# == Schema Information
#
# Table name: part_list_entries
#
#  id          :integer          not null, primary key
#  part_id     :integer
#  item_id     :integer
#  amount      :integer
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  part_number :string
#
class PartListEntry < ApplicationRecord
	belongs_to :part, :class_name => 'Part', :touch => true
	belongs_to :item, :class_name => 'Part'
	belongs_to :part_eager_all, -> { eager_all }, :class_name => 'Part', :foreign_key => 'part_id', optional: true
	belongs_to :item_eager_all, -> { eager_all }, :class_name => 'Part', :foreign_key => 'item_id', optional: true

	validates :amount, numericality: { only_integer: true, greater_than_or_equal_to: 1 }, presence: true
	validates_uniqueness_of :item, scope: :part_id
	validate :year_validation

	private
		def year_validation
			if !part.year.nil? && !item.year.nil? && item.year > part.year
				errors.add(:item, I18n.t('errors.messages.part_list_year'))
			end
		end
end
