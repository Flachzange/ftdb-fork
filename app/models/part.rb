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
#
class Part < ApplicationRecord
	COLORS = ["schwarz", "grün", "pink", "chrom-farben (silber)", "weiß", "rot", "violett", "orange", "braun", "transparent", "blau", "grau", "gelb"]
	LANGUAGES = ["de", "ru", "en", "nl", "es", "pt", "fr", "dt", "ju", "ft", "ml", "it"]

	belongs_to :part_group
	has_many :hist_numbers, -> { order(year: :asc) }, :class_name => 'PartHistNumber', dependent: :destroy
	has_many :part_list, :class_name => 'PartListEntry'
	has_many :contained, :class_name => 'PartListEntry', inverse_of: :item

  	accepts_nested_attributes_for :hist_numbers, :allow_destroy => true

	before_save :update_number

	def color1
		COLORS[read_attribute(:color1)] if !read_attribute(:color1).nil?
	end

	def color1= (value)
		write_attribute(:color1, COLORS.index(value))
	end

	def color2
		COLORS[read_attribute(:color2)] if !read_attribute(:color2).nil?
	end

	def color2= (value)
		write_attribute(:color2, COLORS.index(value))
	end

	def language
		LANGUAGES[read_attribute(:language)] if !read_attribute(:language).nil?
	end

	def language= (value)
		write_attribute(:language, LANGUAGES.index(value))
	end

	def update_number
		self.current_number = self.hist_numbers.last&.number
	end

	def colors
		[color1, color2].compact
	end

	def title
		ret = part_group.title
		ret += " #{I18n.t(color1)}" if !color1.blank?
		ret += " (#{current_number})" if !current_number.blank?
		return ret
	end
end
