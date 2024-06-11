module ApplicationHelper
	# Returns the full title on a per-page basis.
	def full_title (page_title = '')
		base_title = "ft-Datenbank"
		if page_title.empty?
			base_title
		else
			"#{base_title} | #{page_title}"
		end
	end

	def is_number?(s)
		true if Float(s) rescue false
	end
end
