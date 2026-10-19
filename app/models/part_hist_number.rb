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
	belongs_to :part, :touch => true

	validates :year, numericality: { only_integer: true, greater_than_or_equal_to: 1960, allow_nil: true }, presence: true
	#validate :uniqueness_validation # disabled 2025-11-05: Sternlasche with 31581 in grey & red in the same year
	validates_uniqueness_of :part, :scope => [:year, :number]
	validates :number, presence: true, exclusion: { in: ["-"] }, if: -> {part.hist_numbers.size >= 2 and self == part.hist_numbers.sort{|a, b| a.year && b.year ? a.year <=> b.year : a ? -1 : 1 }.last}

	private
		def uniqueness_validation
			if !number.blank?
				numbers = PartHistNumber.where(number: number).where(year: year)
				numbers = numbers.where.not(id: id) if !id.nil?
				if numbers.exists?
					errors.add(:number, I18n.t('errors.messages.hist_num_uniqueness'))
				end
			end
		end
end
