class PartsController < ApplicationController
	http_basic_authenticate_with name: "admin", password: Rails.configuration.admin_password, only: [:create, :update, :destroy]

	def index
		respond_to do |format|
			format.html do
				@categories = Category.where(:parent => nil)
			end
			format.json do
				parts = Part.eager_load(:part_group).eager_load(:hist_numbers).eager_load(:part_group => :category)
				if !params[:filters].blank?
					JSON.parse(params[:filters]).each do |key, value|
						next if value.blank?
						value = value.downcase
						case key
						when "part_group.title"
							parts = parts.where("lower(part_groups.title) LIKE ?", "%#{value}%")
						when "current_number"
							parts = parts.where("lower(current_number) LIKE ?", "%#{value}%")
						when "remarks"
							parts = parts.where("lower(parts.remarks) LIKE ?", "%#{value}%")
						when "part_group.remarks"
							parts = parts.where("lower(part_groups.remarks) LIKE ?", "%#{value}%")
						when "colors"
							color = Part::COLORS.index(value.to_sym)
							parts = parts.where("color1 = ? or color2 = ?", color, color)
						when "language"
							lang = Part::LANGUAGES.index(value.to_sym)
							parts = parts.where(:language => lang)
						end
					end
				end
				if !params[:searchtext].blank?
					params[:searchtext].split().each do |s|
						s = s.downcase

						searchCond = Part.where("0=1")
						searchCond = searchCond.or(Part.where('lower(current_number) LIKE ?', "%#{s}%")) if params[:searchcolums]&.include? 'current_number'
						searchCond = searchCond.or(Part.where('lower(part_hist_numbers.number) LIKE ?', "%#{s}%")) if params[:searchcolums]&.include? 'hist_numbers'
						searchCond = searchCond.or(Part.where('lower(part_groups.title) LIKE ?', "%#{s}%")) if params[:searchcolums]&.include? 'part_group.title'
						searchCond = searchCond.or(Part.where('lower(parts.remarks) LIKE ?', "%#{s}%")) if params[:searchcolums]&.include? 'remarks'
						searchCond = searchCond.or(Part.where('lower(part_groups.remarks) LIKE ?', "%#{s}%")) if params[:searchcolums]&.include? 'part_group.remarks'
						parts = parts.merge(searchCond)
					end
				end
				if !params[:category].blank?
					parts = parts.where(:part_groups => {:categories => {:id => Category.find_by_id(params[:category]).all_categories}})
				end
				parts = parts.paginate(page: params[:page], per_page: params[:size])
				sortBy0 = case params[:sortBy0]
					when "remarks" then "parts.remarks"
					when "part_group.title" then "part_groups.title"
					when "part_group.weight" then "part_groups.weight"
					when "part_group.remarks" then "part_groups.remarks"
					else params[:sortBy0] || "parts.id"
				end
				@parts = parts.order("#{sortBy0} #{params[:sortAsc0] == 'false' ? 'DESC' : 'ASC'}")
				@totalElements = @parts.count
			end
		end
	end

	def show
		@part = Part.find(params[:id])
		@category = @part.part_group.category
	end

	def overlay
		@part = Rails.cache.fetch ["parts_overlay", Part.all.cache_key, params[:part_id]], expirese: 1.hour do
			Part.find(params[:part_id])
		end
		render :layout => "overlay"
	end

	def partlist
		@partlist = Part.find(params[:part_id]).part_list
	end

	def partlistFtdb30TicketNumber
		@partlist = Part.find_by_ftdb30TicketNumber(params[:id]).part_list
		render :action => 'partlist'
	end

	def contained
		@partlist = Part.find(params[:part_id]).contained
	end

	def variants
		@variants = Part.find(params[:part_id]).part_group.variants
	end

	def showsfpartsid
		@part = Part.find_by_sfpartsid(params[:id] || params[:ArticleVariantId])
		@category = @part.part_group.category
		render :action => 'show'
	end

	def showFtdb30TicketNumber
		@part = Part.find_by_ftdb30TicketNumber(params[:id])
		@category = @part.part_group.category
		render :action => 'show'
	end

	def attachmentFtdb30TicketNumber
		@attachment = Attachment.find_by_ftdb30TicketNumber(params[:id])
		redirect_to @attachment.file
	end

	def new
		@part = Part.new
	end

	def create
		@part = Part.new(part_params)

		if @part.save
			flash[:success] = t('flash.update', name: @part.title)
			redirect_to @part
		else
			render :new, status: :unprocessable_entity
		end
	end

	def edit
		@part = Part.find(params[:id])
	end

	def update
		@part = Part.find(params[:id])

		if @part.update(part_params)
			flash[:success] = t('flash.update', name: @part.title)
			redirect_to @part
		else
			render :edit, status: :unprocessable_entity
		end
	end

	def destroy
		@part = Part.find(params[:id])
		@part.destroy
		flash[:success] = t('flash.destroy', name: @part.title)

		redirect_to root_path, status: :see_other
	end

	private
		def part_params
			params.require(:part).permit(:year, :color1, :color2, :language, :remarks, :image, hist_numbers_attributes: [:id, :number, :year, :_destroy], attachments_attributes: [:id, :title, :file, :_destroy], part_list_attributes: [:id, :_destroy, :amount, :item_id])
		end
end
