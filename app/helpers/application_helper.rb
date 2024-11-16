module ApplicationHelper
	JWT_PUBLIC_KEY = OpenSSL::PKey.read(Base64.decode64("MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAq4lStQE3EI2n+H+jzUoDHIS+RvadLuazaQkvmxDod6vZ0Yqb3n7gm0H9PSEPwZ811pnhxAxtwTyLJ6k9S6zaBHginqN+QBksAclNrBrOfhWHZOo8sTFpa6KLC6+xr40BDZV6bT7EmyU2y2dqjYtVsvNUAR50htsTAuz4SM+aA+U2iTUTNS5W/b3V41wLz+3y1xSkkGaU82V6n/G2eVoh/GH9kJ3jAwVOfzE6SLCCNoEr6iqYzNSAsm+gaVj93SvxMEVlO4aI34nRw4gKWzS2C9oEonY81zsIUohwHE7RP94y2OSkfPMo4TDYR+oEmfi+Ou8xn6VQ5TAKzVfTGQwPXwIDAQAB"))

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

	def map_group(jwt_payload)
		return :admin if jwt_payload["groups"].include? "/ftdb-admins"
		return :editor if jwt_payload["groups"].include? "/ftdb-editoren"
		return :user
	end

	def get_user
		if !request.headers["HTTP_AUTHORIZATION"].blank?
			token = request.headers["HTTP_AUTHORIZATION"].split(" ")[1]
			decoded_token = JWT.decode(token, JWT_PUBLIC_KEY, !Rails.env.development?, { algorithm: 'RS256' })
			payload = decoded_token[0]
			group = map_group(payload)
			user = User.create_with(group: group).find_or_create_by(username: payload["preferred_username"])
			if user.group != group
				user.group=group
				user.save
			end
			return user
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
