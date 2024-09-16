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

	def edit_allowed?
		get_user&.group == :editor || get_user&.group == :admin
	end

	def get_user
		if request.headers["token"] == Rails.configuration.admin_password
			request.headers["X-Webauth-User"].blank? ? nil : User.create_with(group: :user).find_or_create_by(username: request.headers["X-Webauth-User"])
		end
	end

	def signed_in_editor?
		if !edit_allowed?
			head :unauthorized
		end
	end

	def signed_in_user?
		if get_user.nil?
			head :unauthorized
		end
	end
end
