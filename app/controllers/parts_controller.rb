class PartsController < ApplicationController
	before_action :signed_in_editor?,  only: [:create, :edit, :update, :destroy, :newpartgroup, :editmovegroup, :updatemovegroup]
	before_action :signed_in_admin?,  only: [:restore]

	def index
		respond_to do |format|
			format.html do
				if !params[:number].blank?
					number = params[:number]
					year = params[:year].blank? ? Date.today.year : params[:year]
					part = PartHistNumber.where("number = ? and year <= ?", number, year).order(year: :desc).limit(1).first&.part
					if part.nil?
						head :not_found
					else
						redirect_to part_path(part)
					end
				else
					last = Category.order(:updated_at).last
					if stale?(last_modified: last.updated_at.utc, etag: last.cache_key_with_version + (@user&.cache_key_with_version || "") + helpers.asset_path("application.js") + helpers.asset_path("parts_vue.js"))
						@categories = Category.where(:parent => nil)
					end
				end
			end
			format.json do
				last = Part.order(:updated_at).last
				if stale?(last_modified: last.updated_at.utc, etag: last.cache_key_with_version + (@user&.cache_key_with_version || ""))
					parts = get_parts
					@totalElements = params[:size].to_i > 0 ? parts.total_entries : parts.count
					@parts = parts
					part_ids = @parts.select { |part| part.id }
					if @user and !params[:include_my_parts].blank?
						@my_parts = @user.my_parts.includes(:part).where(:part => {id: part_ids})
					end
				end
			end
			format.pdf do
				last = Part.order(:updated_at).last
				if stale?(last_modified: last.updated_at.utc, etag: last.cache_key_with_version)
					partlistprint = get_parts.map{|part| {part: part, part_number: part.current_number}}
					pdf = PartPdf.new(partlistprint).table
					send_data pdf.render, filename: "#{I18n.transliterate(t('part.other'))}.pdf", type: "application/pdf"
				end
			end
			format.rss do
				last = Part.order(:updated_at).last
				@parts = Rails.cache.fetch ["parts_rss", last.cache_key_with_version], expirese: 1.hour do
					Part.order(updated_at: :desc).limit(24)
				end
			end
		end
	end

	def show
		@part = Part.eager_attachments.find(params[:id])
		@category = @part.part_group.category
	end

	def showhist
		part = Part.find(params[:part_id])
		@snapshot, @part = part.histentry(params[:idx].to_i)
		if @part.nil?
			head :not_found
		else
			@category = @part.part_group.category
			render :action => 'show'
		end
	end

	def overlay
		@part = Part.find(params[:part_id])
		if stale?(last_modified: @part.updated_at.utc, etag: @part.cache_key_with_version)
			render :layout => "overlay"
		end
	end

	def partlist
		last = PartListEntry.order(:updated_at).last
		if stale?(last_modified: last.updated_at.utc, etag: last.cache_key_with_version)
			@partlist = PartListEntry.includes(:item_eager_all).where(:part_id => params[:part_id])
			respond_to do |format|
				format.json do
				end
				format.pdf do
					partlistprint = @partlist.map{|entry| {part: entry.item_eager_all, part_number: entry.part_number, amount: entry.amount}}
					pdf = PartPdf.new(partlistprint).header(t(:partlist, name: @partlist.first.part.base_title)).table
					send_data pdf.render, filename: "#{I18n.transliterate(t(:partlist, name: @partlist.first.part.base_title))}.pdf", type: "application/pdf"
				end
			end
		end
	end

	def supplements
		@supplement_groups = Part.find(params[:part_id]).supplement_groups
	end

	def attachments
		@attachments = Attachment.where(:part_id => params[:part_id])
	end

	def restore
		part = Part.find(params[:part_id])
		snapshot = part.snapshots[params[:idx].to_i]
		return head :not_found unless snapshot
		PartSnapshotRestore.new(part, snapshot).call
		redirect_to part_path(part), status: :see_other
	rescue PartSnapshotRestore::Conflict
		flash[:danger] = t('restore.conflict')
		redirect_to part_path(part, accordion: "history"), status: :see_other
	end

	def partlisthist
		part = Part.find(params[:part_id])
		@snapshot, @part = part.histentry(params[:idx].to_i)
		@partlist = @part.part_list
		render :action => 'partlist'
	end

	def partlistFtdb30TicketNumber
		@partlist = Part.find_by!(ftdb30TicketNumber: params[:id]).part_list
		render :action => 'partlist'
	end

	def contained
		last = PartListEntry.order(:updated_at).last
		if stale?(last_modified: last.updated_at.utc, etag: last.cache_key_with_version)
			fresh_when last_modified: last.updated_at.utc, etag: last.cache_key_with_version
			@partlist = PartListEntry.includes(:part_eager_all).where(:item_id => params[:part_id])
		end
	end

	def variants
		@part = Part.find(params[:part_id])

		if stale?(last_modified: @part.updated_at.utc, etag: @part.cache_key_with_version)
			fresh_when last_modified: @part.updated_at.utc, etag: @part.cache_key_with_version
			@variants = Part.eager_group.find(params[:part_id]).part_group.variants
		end
	end

	def showsfpartsid
		@part = Part.eager_attachments.find_by!(sfpartsid: (params[:id] || params[:ArticleVariantId]).to_s)
		@category = @part.part_group.category
		render :action => 'show'
	end

	def showFtdb30TicketNumber
		@part = Part.eager_attachments.find_by!(ftdb30TicketNumber: params[:id])
		@category = @part.part_group.category
		render :action => 'show'
	end

	def attachmentFtdb30TicketNumber
		@attachment = Attachment.find_by!(ftdb30TicketNumber: params[:id])
		if @attachment.file.attached?
			redirect_to @attachment.file
		else
			redirect_to @attachment.link, allow_other_host: true
		end
	end

	def new
		@part = Part.find(params[:id]).part_group.variants.build
		@part.hist_numbers.build
		@part.attachments.build
		@category = @part.part_group.category
		Part.find(params[:id]).part_list.each do |pl|
			@part.part_list.build(item_id: pl.item_id, amount: pl.amount)
		end
		Part.find(params[:id]).supplements.each do |link|
			@part.supplements.build(item_id: link.item_id, kind: link.kind, online_only: link.online_only)
		end
	end

	def newpartgroup
		@category = Category.find(params[:part_id])
		part_group = @category.part_groups.build
		@part = part_group.variants.build
		@part.hist_numbers.build
		@part.attachments.build
		100.times { |i| @part.part_list.build }
		render :new
	end

	def create
		return create_supplement_article if request.format.json?
		params = part_params
		part_list_params = params.delete(:part_list_attributes)
		group_params = params.delete(:part_group_attributes)
		part_group = !group_params[:id].blank? ? PartGroup.find(group_params[:id]) : Category.find(group_params[:category_id]).part_groups.build(group_params)
		@part = part_group.variants.build(params)
		@category = @part.part_group.category
		ActiveRecord::Base.transaction do
			part_group.update(group_params)
			if not part_list_params.nil?
				part_list_params.values.each do |pl|
					@part.part_list.build(item_id: pl["item_id"], amount: pl["amount"]) if !pl["item_id"].blank? || !pl["amount"].blank?
				end
			end

			if @part.save
				@part.create_snapshot!(user: @user)
				flash[:success] = t('flash.update', name: @part.title)
				redirect_to @part
			else
				flash[:danger] = t('flash.error')
				flash[:danger] = @part.errors.messages[:part_group].to_sentence if @part.errors.messages.has_key? :part_group
				render :new, status: :unprocessable_entity
			end
		end
	end

	def edit
		@part = Part.find(params[:id])
		@category = @part.part_group.category
		if @part.hist_numbers.size == 0
			@part.hist_numbers.build
		end
		if @part.attachments.size == 0
			@part.attachments.build
		end
	end

	def update
		@part = Part.find(params[:id])

		if @part.update(part_params)
			@part.create_snapshot!(user: @user)
			flash[:success] = t('flash.update', name: @part.title)
			redirect_to @part
		else
			flash[:danger] = t('flash.error')
			flash[:danger] = @part.errors.messages[:part_group].to_sentence if @part.errors.messages.has_key? :part_group
			render :edit, status: :unprocessable_entity
		end
	end

	def editmovegroup
		@part = Part.find(params[:part_id])
	end

	def updatemovegroup
		@part = Part.find(params[:part_id])
		move = params.require(:part).permit(:part_group_id, :copy_remarks)
		PartGroupMove.call(@part, target_id: move.require(:part_group_id),
			copy_remarks: move[:copy_remarks] == "1", user: @user)
		flash[:success] = t('flash.update', name: @part.title)
		redirect_to @part
	rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotDestroyed => error
		flash.now[:danger] = error.record.errors.full_messages.to_sentence.presence || t('flash.error')
		@part.reload
		render :editmovegroup, status: :unprocessable_entity
	end

	def destroy
		@part = Part.find(params[:id])

		# only admin may delete old parts with permalinks
		if (!@part.ftdb30TicketNumber.nil? or !@part.sfpartsid.nil?) and @user.group != :admin
			flash[:danger] = t('errors.messages.permalink')
			render :show, status: :unprocessable_entity
			return
		end
		if MyPart.where(part_id: params[:id]).count > 0
			flash[:danger] = t('my_part.count')
			render :show, status: :unprocessable_entity
			return
		end

		if @part.last_supplement_variant?
			flash[:danger] = t('supplement.in_use')
			redirect_to part_path(@part), status: :see_other
			return
		end

		part_group = @part.part_group
		category = part_group.category
		@part.destroy
		MyPart.where(:part_id => params[:id]).destroy_all
		if part_group.variants.count == 0
			part_group.destroy
		end
		flash[:success] = t('flash.destroy', name: @part.title)

		redirect_to category_path(category), status: :see_other
	end

	private
		# The dialog on the edit page creates an article with its PDF in one step.
		def create_supplement_article
			# JSON requests skip this check in OAuth mode, but this one writes.
			verify_authenticity_token
			attrs = part_params
			group = attrs.delete(:part_group_attributes) || {}
			@part = nil
			ActiveRecord::Base.transaction do
				part_group = PartGroup.new(title: group[:title], category_id: group[:category_id])
				@part = Part.new(attrs.merge(part_group: part_group))
				raise ActiveRecord::Rollback unless part_group.valid? && @part.save
				@part.create_snapshot!(user: @user)
			end
			if @part.persisted? && Part.exists?(@part.id)
				render :show, status: :created
			else
				render json: { errors: supplement_article_errors(@part) }, status: :unprocessable_entity
			end
		end

		def supplement_article_errors(part)
			labels = { "title" => t('part.title'), "category" => t('category.one'), "number" => t('part.hist_numbers.one'), "year" => t('part.year'), "file" => t('attachment.file') }
			errors = part.part_group.errors.to_a.empty? ? part.errors : part.part_group.errors
			errors.map { |error| [labels[error.attribute.to_s[/\w+\z/]], error.message].compact.join(": ") }.uniq
		end

		def part_params
			permit_group = [:id, :title, :english_title, :weight, :remarks, :category_id, :length, :width, :height, :inlay]
			permit = [:alternative_title, :year, :color1, :color2, :color3, :language, :remarks, :image, :bio, :inlay, :english_title, *Part::MEASURES, *Part::OWN_VALUES.keys, :model_count, :price, :price_currency, :base_price, hist_numbers_attributes: [:id, :number, :year, :_destroy], prod_periods_attributes: [:id, :from, :until, :_destroy], attachments_attributes: [:id, :title, :file, :_destroy], part_list_attributes: [:id, :_destroy, :amount, :item_id], supplements_attributes: [:id, :_destroy, :item_id, :kind, :online_only], part_group_attributes: permit_group, note_attributes: [:body]]
			params.require(:part).permit(permit)
		end

		TITLE_MATCH = "lower(part_groups.title) LIKE :term OR lower(coalesce(parts.alternative_title, '')) LIKE :term".freeze

		SEARCH_TITLE = "#{TITLE_MATCH} OR lower(coalesce(#{Part.effective_sql("english_title")}, '')) LIKE :term".freeze

		# Columns the list can be sorted by, besides those of the article itself.
		SORT_COLUMNS = {
			"changedate" => "parts.updated_at",
			"part_group.category.id" => "categories.id",
			"part_group.category.title" => "categories.title",
			"price" => "parts.price_cents",
			"price.base_price" => "parts.base_price",
			**%w[title remarks weight length width height].to_h { |name| ["part_group.#{name}", "part_groups.#{name}"] },
		}.freeze

		def sort_column(name)
			case name
				when "base_title" then Arel.sql("COALESCE(parts.alternative_title, part_groups.title)")
				when *Part::MEASURES then Arel.sql(Part.effective_sql(name))
				when *Part.column_names then "parts.#{name}"
				else SORT_COLUMNS[name] or raise ActionController::BadRequest, "Unknown sort field"
			end
		end

		def list_filters
			filters = JSON.parse(params[:filters])
			raise ActionController::BadRequest, "Invalid filters" unless filters.is_a?(Hash) && filters.values.none?(Enumerable)
			filters.transform_values(&:to_s)
		rescue JSON::ParserError
			raise ActionController::BadRequest, "Invalid filters"
		end

		def changedate_from
			DateTime.parse(params[:changedateFrom])
		rescue Date::Error
			raise ActionController::BadRequest, "Invalid date"
		end

		def get_parts
			%i[filters searchtext changedateFrom page size sortBy sortAsc].each do |name|
				raise ActionController::BadRequest, "Invalid #{name}" if params[name].is_a?(Array) || params[name].is_a?(ActionController::Parameters)
			end
			i18nColorsToKey = Part::COLORS.map {|col| [I18n.t(col, scope: "colors").downcase, Part::COLORS.index(col)]}.to_h
			parts = Part.eager_all
			if !params[:filters].blank?
				list_filters.each do |key, value|
					next if value.blank?
					next if !params[:searchcolums].blank? and !params[:searchcolums]&.include? key
					wildcardvalue = value.downcase.gsub("*", "%")
					wildcardvalue = "%" + wildcardvalue + "%" if !wildcardvalue.include? "%" # only do contains if this is not a wildcard search
					case key
					when "part_group.title"
						parts = parts.where(TITLE_MATCH, term: wildcardvalue)
					when "current_number"
						parts = parts.where("lower(current_number) LIKE ?", "#{wildcardvalue}")
					when "remarks"
						parts = parts.where("lower(parts.remarks) LIKE ?", "#{wildcardvalue}")
					when "part_group.remarks"
						parts = parts.where("lower(part_groups.remarks) LIKE ?", "#{wildcardvalue}")
					when "colors"
						color = Part::COLORS.index(value.to_sym)
						parts = parts.where("color1 = ? or color2 = ? or color3 = ?", color, color, color)
					when "language"
						lang = Part::LANGUAGES.index(value.to_sym)
						parts = lang ? parts.where(:language => lang) : parts.none
					when "bio"
						parts = parts.where("parts.bio = ?", ActiveModel::Type::Boolean.new.cast(value))
					end
				end
			end
			if !params[:searchtext].blank?
				params[:searchtext].split(/ (?=(?:[^\"]*\"[^\"]*\")*[^\"]*$)/).each do |s| # https://stackoverflow.com/questions/18893390/splitting-on-comma-outside-quotes
					s = s.remove('"').downcase
					neg = s.starts_with? "-"
					s = s.delete_prefix("-") if neg
					next if s.length == 0
					next if s.downcase == "fischertechnik" # LLM searches for fischertechnik..

					if not neg
						searchCond = Part.where("0=1")
						searchCond = searchCond.or(Part.where('lower(current_number) LIKE ?', "%#{s}%")) if params[:searchcolums].blank? or params[:searchcolums]&.include? 'current_number'
						searchCond = searchCond.or(Part.where('lower(part_hist_numbers.number) LIKE ?', "%#{s}%")) if params[:searchcolums].blank? or params[:searchcolums]&.include? 'hist_numbers'
						searchCond = searchCond.or(Part.where(SEARCH_TITLE, term: "%#{s}%")) if params[:searchcolums].blank? or params[:searchcolums]&.include? 'part_group.title'
						searchCond = searchCond.or(Part.where('lower(parts.remarks) LIKE ?', "%#{s}%")) if params[:searchcolums].blank? or params[:searchcolums]&.include? 'remarks'
						searchCond = searchCond.or(Part.where('lower(part_groups.remarks) LIKE ?', "%#{s}%")) if params[:searchcolums].blank? or params[:searchcolums]&.include? 'part_group.remarks'
						searchCond = searchCond.or(Part.where('lower(categories.title) LIKE ?', "%#{s}%")) if params[:searchcolums].blank? or params[:searchcolums]&.include? 'part_group.category.title'
						if params[:searchcolums].blank? or params[:searchcolums]&.include? 'colors'
							i18nColorsToKey.keys().grep(/#{Regexp.quote(s)}/).map {|i18ncolor| i18nColorsToKey[i18ncolor]}.each do |color|
								searchCond = searchCond.or(Part.where("color1 = ? or color2 = ? or color3 = ?", color, color, color))
							end
						end
					else
						searchCond = Part.where("1=1")
						searchCond = searchCond.and(Part.where.not("lower(coalesce(current_number, '')) LIKE ?", "%#{s}%")) if params[:searchcolums].blank? or params[:searchcolums]&.include? 'current_number'
						searchCond = searchCond.and(Part.where("NOT EXISTS (SELECT 1 FROM part_hist_numbers numbers WHERE numbers.part_id = parts.id AND lower(numbers.number) LIKE ?)", "%#{s}%")) if params[:searchcolums].blank? or params[:searchcolums]&.include? 'hist_numbers'
						searchCond = searchCond.and(Part.where.not(SEARCH_TITLE, term: "%#{s}%")) if params[:searchcolums].blank? or params[:searchcolums]&.include? 'part_group.title'
						searchCond = searchCond.and(Part.where.not("lower(coalesce(parts.remarks, '')) LIKE ?", "%#{s}%")) if params[:searchcolums].blank? or params[:searchcolums]&.include? 'remarks'
						searchCond = searchCond.and(Part.where.not("lower(coalesce(part_groups.remarks, '')) LIKE ?", "%#{s}%")) if params[:searchcolums].blank? or params[:searchcolums]&.include? 'part_group.remarks'
						searchCond = searchCond.and(Part.where.not("lower(coalesce(categories.title, '')) LIKE ?", "%#{s}%")) if params[:searchcolums].blank? or params[:searchcolums]&.include? 'part_group.category.title'
						if params[:searchcolums].blank? or params[:searchcolums]&.include? 'colors'
							i18nColorsToKey.keys().grep(/#{Regexp.quote(s)}/).map {|i18ncolor| i18nColorsToKey[i18ncolor]}.each do |color|
								searchCond = searchCond.and(Part.where.not("coalesce(color1, -1) = ? or coalesce(color2, -1) = ? or coalesce(color3, -1) = ?", color, color, color))
							end
						end
					end

					parts = parts.merge(searchCond)
				end
			end
			if !params[:category].blank?
				parts = parts.where(:part_groups => {:categories => {:id => Category.where(id: params[:category].to_s.split(",")).flat_map(&:all_categories)}})
			end
			if !params[:changedateFrom].blank?
				date = changedate_from
				parts = parts.where("parts.updated_at >= ? or part_groups.updated_at >= ?", date, date)
			end
			if params[:size].to_i > 0
				raise ActionController::BadRequest, "Invalid page" unless [params[:page].presence || 1, params[:size]].all? { |number| number.to_i.between?(1, 10**9) }
				parts = parts.paginate(page: params[:page].presence&.to_i, per_page: params[:size])
			end
			sort = {} # ruby guarantees constent key order on a hash
			params[:sortBy] = "id" if params[:sortBy].blank?
			params[:sortBy].split(",").each_with_index do |sortBy, i|
				next if sortBy == "amount"
				sortBy = sort_column(sortBy)
				sortAsc = params[:sortAsc]&.split(",")&.dig(i) == 'false' ? :desc : :asc
				sort[sortBy] = sortAsc
			end
			sort["parts.id"] = :asc unless sort.has_key? "parts.id" # also 2nd sort on unique key so order is predictive
			parts = sort.length == 0 ? parts : parts.order(sort)
		end
end
