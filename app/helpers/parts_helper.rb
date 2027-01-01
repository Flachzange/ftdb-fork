module PartsHelper

	# Small print behind the name of a revision. Empty fields take no space.
	def supplement_details(variant, first)
		details = []
		details << variant.alternative_title if first
		details << t(variant.language, scope: :languages) if variant.language
		details << variant.remarks.to_s.squish.truncate(80, separator: " ")
		details.compact_blank.join(" · ")
	end

	# Imported titles start with their upload time.
	def supplement_file_title(attachment)
		attachment.title.sub(/\A\d{4}-\d\d-\d\d \d\d:\d\d - /, "")
	end
end
