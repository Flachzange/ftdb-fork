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

	# A value of this article next to the one of its group. Unless it differs, the
	# field repeats the value of the group and is not submitted.
	def own_value_cell(form, flag, label, on:, errors:, hint: t("part.form.empty_unknown"), &block)
		messages = Array(errors).flat_map { |attribute| @part.errors.full_messages_for(attribute) }.uniq
		id = "part_#{flag}"
		toggle = if flag == :own_title
			check_box_tag(nil, "1", on, id: id, class: "btn-check", autocomplete: "off")
		else
			form.check_box(flag, {checked: on, class: "btn-check", autocomplete: "off"})
		end
		tag.div(class: "compare-own", data: {own_value: true}) do
			safe_join([
				tag.div(class: "compare-label") do
					safe_join([
						tag.span(label),
						toggle,
						label_tag(id, class: "btn btn-sm #{on ? "btn-primary" : "btn-outline-secondary"}") do
							safe_join([tag.span(t("part.form.differs"), data: {when: "shared"}, hidden: on), tag.span(t("part.form.as_shared"), data: {when: "own"}, hidden: !on), tag.span(" #{label}", class: "visually-hidden")])
						end
					])
				end,
				capture(&block),
				tag.div(hint, class: "form-text", data: {when: "own"}, hidden: !on),
				*messages.map { |message| tag.div(message, class: "text-danger") }
			])
		end
	end

	def inlay_options
		Part::INLAYS.map { |inlay| [t(inlay, scope: "part.inlays"), inlay] }
	end
end
