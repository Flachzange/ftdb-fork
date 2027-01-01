# == Schema Information
#
# Table name: part_groups
#
#  id            :integer          not null, primary key
#  title         :string
#  weight        :float
#  remarks       :text
#  sfpartsid     :string
#  category_id   :integer
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  length        :float
#  width         :float
#  height        :float
#  english_title :string
#
class PartGroup < ApplicationRecord
	belongs_to :category
	has_many :variants, -> { eager_attachments.order(:current_number => :asc) }, :class_name => "Part", dependent: :destroy

	normalizes :english_title, with: ->(name) { name.strip.presence }
	validates :title, presence: true
	validates :length, numericality: { greater_than_or_equal_to: 0, allow_nil: true }
	validates :width, numericality: { greater_than_or_equal_to: 0, allow_nil: true }
	validates :height, numericality: { greater_than_or_equal_to: 0, allow_nil: true }
	validates_uniqueness_of :title, :scope => [:category]
	validate :no_variant_title_collision, if: -> { persisted? && will_save_change_to_title? }

	# What an article would lose when it moves from this group to another one.
	def shared_text(target = nil)
		english = "#{I18n.t('part.english_title')}: #{english_title}" if english_title.present? && english_title != target&.english_title
		[english, remarks.presence].compact.join("\n\n")
	end

	private

	def no_variant_title_collision
		rows = Part.where(part_group_id: id, alternative_title: [nil, title])
		if rows.group(*Part::VARIANT_FIELDS).having("COUNT(*) > 1").exists?
			errors.add(:title, I18n.t('errors.messages.takenVariant'))
		end
	end
end
