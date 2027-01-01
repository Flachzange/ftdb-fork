# == Schema Information
#
# Table name: part_supplements
#
#  id          :integer          not null, primary key
#  part_id     :integer          not null
#  item_id     :integer          not null
#  kind        :string           default("instruction"), not null
#  online_only :boolean          default(FALSE), not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#
# Links a kit (part) to an instruction or another enclosed document (item).
# The link names one article but stands for its whole group: all revisions of
# a document are variants. It does not store the group id because groups are
# deleted when their last article moves.
class PartSupplement < ApplicationRecord
	INSTRUCTIONS = %w[instruction additional].freeze
	KINDS = (INSTRUCTIONS + %w[booklet poster other]).freeze

	belongs_to :part, :class_name => 'Part', inverse_of: :supplements, :touch => true
	belongs_to :item, :class_name => 'Part', inverse_of: :supplement_of

	validates :kind, inclusion: { in: KINDS }
	validates_uniqueness_of :item_id, scope: :part_id
	validate :not_itself

	# Categories have no type, so go by the name. Matches below another match are
	# covered by their parent. Empty if an installation has no such category.
	def self.instruction_categories
		matches = Category.where("lower(title) LIKE ?", "%anleitung%").to_a
		matches.reject { |category| (category.all_parents - [category]).intersect?(matches) }
	end

	# Point links at a remaining variant when an article leaves its group.
	def self.repoint(item, group_id)
		links = where(item_id: item.id).to_a
		return if links.empty?
		variant_ids = Part.where(part_group_id: group_id).where.not(id: item.id).order(:id).ids
		return if variant_ids.empty?
		links.each do |link|
			if where(part_id: link.part_id, item_id: variant_ids).exists?
				link.destroy!
			else
				target = variant_ids.find { |id| id != link.part_id }
				link.update!(item_id: target) if target
			end
		end
	end

	def instruction?
		INSTRUCTIONS.include?(kind)
	end

	private
		def not_itself
			errors.add(:item, I18n.t('errors.messages.supplement_self')) if item && item == part
		end
end
