module ApplicationHelper
	def blank_to_nbsp(value)
		value.blank? ? "&nbsp;".html_safe : value
	end

	# Returns the full title on a per-page basis.
	def full_title (page_title = '')
		base_title = "ft-Datenbank"
		if page_title.empty?
			base_title
		else
			"#{base_title} | #{page_title}"
		end
	end
end
