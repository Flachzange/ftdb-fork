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
		@user&.group == :editor || @user&.group == :admin
	end

	def map_group(jwt_payload)
		roles = jwt_payload.dig("resource_access", "ftdb4", "roles")
		return :admin if roles&.include? "admin"
		return :editor if roles&.include? "editor"
		return :user
	end

	def get_user
		if !request.headers["HTTP_AUTHORIZATION"].blank?
			token = request.headers["HTTP_AUTHORIZATION"].split(" ")[1]
			jwt_public_key = Rails.application.config.respond_to?(:jwt_public_key) ? Rails.configuration.jwt_public_key : nil
			decoded_token = JWT.decode(token, jwt_public_key, !Rails.env.development?, { algorithm: 'RS256' })
			payload = decoded_token[0]
			group = map_group(payload)
			user = User.create_with(group: group).find_or_create_by(username: payload["preferred_username"])
			if user.group != group
				user.group=group
				user.save
			end
			return user
		end
	rescue JWT::ExpiredSignature
		logger.error("JWT Signature expired");
		return nil
	end

	# oauth2-proxy returns to the path in "rd" after the login and validates it.
	def login_url_with_return
		return "/oauth2/sign_in" unless request.get?
		"/oauth2/sign_in?#{{rd: request.fullpath}.to_query}"
	end

	# Send anonymous page views to the login. API and write requests keep the 401.
	def deny_access
		if @user.nil? && request.get? && request.format.html? && request.headers["Accept"].to_s.include?("text/html")
			response.headers["Cache-Control"] = "no-store"
			redirect_to login_url_with_return, status: :see_other
		else
			head :unauthorized
		end
	end

	def signed_in_editor?
		if !edit_allowed?
			deny_access
		end
	end

	def signed_in_admin?
		if @user&.group != :admin
			deny_access
		end
	end

	def signed_in_user?
		if @user.nil?
			deny_access
		end
	end

	def fuzzy_match_part_by_name(title, part_hist_numbers)
		part_hist_numbers.max_by { |hn| DidYouMean::JaroWinkler.distance(title.downcase, hn.part.part_group.title.downcase) }
	end

	def find_part_by_number_and_title(number, title)
		part_hist_numbers = PartHistNumber.where('number like ?', "%#{number.gsub(/[^\d]/, '')}%")
		if part_hist_numbers.size == 1
			return part_hist_numbers[0].part
		elsif part_hist_numbers.size > 1
			return fuzzy_match_part_by_name(title, part_hist_numbers).part
		end
	end

	def format_diff(snapshot_prev, snapshot)
		changes = []
		ActiveSnapshot::Snapshot.diff(snapshot_prev, snapshot).each do |diff|
			if diff[:item_type] == "Part" or diff[:item_type] == "PartGroup" or diff[:item_type] == "PartHistNumber" or diff[:item_type] == "ProdPeriod" or diff[:item_type] == "PartListEntry"
				diff[:changes].except!(:created_at, :updated_at, :image_id, :id, :part_id).each do |field, change|
					old, new = change
					changes.push({field: field, old: old, new: new})
				end
			elsif diff[:item_type] == "Attachment"
				p diff
				old, new = diff[:changes][:title]
				changes.push({field: :attachment, old: old, new: new})
			end
		end unless snapshot_prev.nil?
		return changes
	end
end
