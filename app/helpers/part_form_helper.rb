module PartFormHelper

	# Label, control and the messages of one field. errors: attribute names as
	# the part reports them, e.g. part_group.title.
	def part_field(form, name, label, errors: name, hint: nil, html: {}, &block)
		messages = Array(errors).flat_map { |attribute| @part.errors.full_messages_for(attribute) }.uniq
		tag.div(**html, class: class_names("mb-3", html[:class])) do
			safe_join([
				form.label(name, label, class: "form-label"),
				capture(&block),
				(tag.div(hint, class: "form-text") if hint),
				*messages.map { |message| tag.div(message, class: "text-danger") }
			].compact)
		end
	end

	# The other variants that share the group, for the heading of the shared fields.
	def other_variants(part)
		return Part.none unless part.part_group.persisted?
		Part.eager_group.where(part_group_id: part.part_group.id).where.not(id: part.id).order(:year, :id)
	end

	# Title of a variant without what the whole group has in common.
	def variant_label(variant)
		details = [variant.alternative_title, variant.current_number.presence, part_colors(variant).presence]
		details << t(variant.language, scope: :languages) if variant.language
		details << "(#{variant.year})" if variant.year
		details.compact.join(" ").presence || variant.title
	end

	# Kits are known by their category, so this also works before a kit has a parts
	# list. Without such a category every article may be a kit.
	def kit_category?(category_id)
		ids = kit_category_ids
		ids.empty? || ids.include?(category_id)
	end

	def kit_category_ids
		@kit_category_ids ||= KitCatalog.category_ids
	end
end
