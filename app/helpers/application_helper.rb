module ApplicationHelper
	def blank_to_nbsp(value)
		value.blank? ? "&nbsp;".html_safe : value
	end
end
