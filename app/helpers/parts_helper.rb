module PartsHelper
	# One option per variant group of the category, not one per part.
	def part_group_options(current)
		parts = Part.eager_group.where(part_groups: {category_id: current.category_id}).order(:current_number, :id)
		parts.group_by(&:part_group).map { |group, variants|
			label = part_group_label(group, variants)
			label = t("part_group.current", title: label) if group == current
			[label, group.id]
		}.sort_by { |label, _| label.downcase }
	end

	private

	def part_group_label(group, variants)
		if variants.one?
			part = variants.first
			return part.alternative_title.present? ? "#{group.title} — #{part.title}" : part.title
		end

		# Numbers and individual names keep the group searchable by its variants.
		details = (variants.map(&:current_number) + variants.map(&:alternative_title)).compact_blank.uniq
		label = "#{group.title} (#{t("part_group.variants", count: variants.size)}"
		label += ": #{details.join(", ")}" if details.any?
		"#{label})"
	end
end
