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
#
class Part < ApplicationRecord
	include ApplicationHelper

	COLORS = [:black, :green, :pink, :silver, :white, :red, :purple, :orange, :brown, :transparent, :blue, :grey, :yellow]
	LANGUAGES = [:de, :ru, :en, :nl, :es, :pt, :fr, :ju, :ml, :it]

	belongs_to :part_group
	has_many :hist_numbers, -> { order(year: :asc) }, :class_name => 'PartHistNumber', dependent: :destroy, index_errors: :nested_attributes_order
	has_many :part_list, -> { includes(:item).order('parts.current_number') }, :class_name => 'PartListEntry', dependent: :destroy, index_errors: :nested_attributes_order
	has_many :contained, :class_name => 'PartListEntry', inverse_of: :item
	has_many :attachments, dependent: :destroy, index_errors: :nested_attributes_order
	belongs_to :image, :class_name => 'Attachment', optional: true

	accepts_nested_attributes_for :hist_numbers, :allow_destroy => true, reject_if: :all_blank
	accepts_nested_attributes_for :attachments, :allow_destroy => true, reject_if: :all_blank
	accepts_nested_attributes_for :part_list, :allow_destroy => true, reject_if: :all_blank
	accepts_nested_attributes_for :part_group

	validates :year, numericality: { only_integer: true, greater_than_or_equal_to: 1965, allow_nil: true }

	before_save :before_save

	def color1
		COLORS[read_attribute(:color1)] if !read_attribute(:color1).nil?
	end

	def color1= (value)
		write_attribute(:color1, COLORS.index(value.to_sym))
	end

	def color2
		COLORS[read_attribute(:color2)] if !read_attribute(:color2).nil?
	end

	def color2= (value)
		write_attribute(:color2, COLORS.index(value.to_sym))
	end

	def language
		LANGUAGES[read_attribute(:language)] if !read_attribute(:language).nil?
	end

	def language= (value)
		write_attribute(:language, LANGUAGES.index(value.to_sym))
	end

	def update_number
		self.current_number = self.hist_numbers.last&.number
	end

	def colors
		[color1, color2].compact.uniq
	end

	def title
		ret = part_group.title
		ret += " #{I18n.t(color1, scope: "colors")}" if !color1.blank?
		ret += " #{I18n.t(language, scope: "languages")}" if !language.blank?
		ret += " (#{current_number})" if !current_number.blank?
		return ret
	end

	def image= (value)
		if is_number? value
			value = self.attachments[value.to_i]
		end
		super(value)
	end

	private
		def before_save
			update_number
			if self.image.nil?
				# if only one image attached set this as default
				images = self.attachments.filter { |att| att.file.content_type.starts_with?('image/')}
				if images.length == 1
					self.image = images[0]
				end
			end
		end
end
