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

  def history_allowed?
    !FtdbAuth.local? || @user&.group == :admin
  end

  # Return to the current page after the login. The login page keeps its own target.
  def login_url_with_return
    FtdbAuth.login_url(@return_to || (request.fullpath if request.get?))
  end

  def deny_access
    if @user.nil? && request.format.html? && FtdbAuth.page_view?(request)
      response.headers["Cache-Control"] = "no-store"
      return redirect_to(login_url_with_return, status: :see_other)
    end
    head(FtdbAuth.local? && @user ? :forbidden : :unauthorized)
  end

  def get_user
    request.env.fetch("ftdb.user") { FtdbAuth.provider.current(request) }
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
			if diff[:item_type] == "Part" or diff[:item_type] == "PartGroup" or diff[:item_type] == "PartHistNumber" or diff[:item_type] == "ProdPeriod" or diff[:item_type] == "PartListEntry" or diff[:item_type] == "PartSupplement"
				diff[:changes].except!(:created_at, :updated_at, :image_id, :id, :part_id).each do |field, change|
					old, new = change
					next if Part::OWN_VALUES.key?(field.to_s) && !old && !new # unknown to older snapshots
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
