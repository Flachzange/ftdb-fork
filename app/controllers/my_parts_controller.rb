class MyPartsController < ApplicationController
	# The page itself holds no personal data.
	before_action :signed_in_user?, unless: -> { action_name == "index" && request.format.html? && !FtdbAuth.local? }

	def fetch_my_parts
		my_parts = {}
		@user.my_parts.eager_load(part: [:hist_numbers, part_group: [:category], part_list: [item: [:hist_numbers, part_group: [:category], :image => {file_attachment: :blob}]], :image => {file_attachment: :blob}]).preload(part: [:prod_periods, part_list: {item: :prod_periods}]).each do |my_part|
			if my_part.part.part_list.size == 0
				# Einzelteil
				if !my_parts.has_key? my_part.part.id
					my_parts[my_part.part.id] = my_part
				else
					my_parts[my_part.part.id].count += my_part.count
				end
				my_parts[my_part.part.id].comment = my_part.comment
			else
				# Baukasten
				my_parts[my_part.part.id] = my_part

				if my_part.count > 0
					my_part.part.part_list.each do |part_list_entry|
						if !my_parts.has_key? part_list_entry.item.id
							my_parts[part_list_entry.item.id] = MyPart.new(part: part_list_entry.item, count: my_part.count*part_list_entry.amount)
						else
							my_parts[part_list_entry.item.id].count += my_part.count*part_list_entry.amount
						end
					end
				end
			end
		end

		my_parts.values
	end

	# Kits have their own page. The parts they contain stay in the list.
	def fetch_single_parts
		my_parts = fetch_my_parts
		return my_parts unless KitCatalog.root
		kit_ids = KitCatalog.new(my_parts.map { |my_part| my_part.part.id }).part_ids.to_set
		my_parts.reject { |my_part| kit_ids.include?(my_part.part.id) }
	end
	private :fetch_my_parts, :fetch_single_parts

	def index
		respond_to do |format|
			format.html do
			end
			format.json do
				@my_parts = fetch_my_parts
			end
			format.pdf do
				@my_parts = fetch_single_parts
					.sort{|a,b| a.part.current_number.to_f <=> b.part.current_number.to_f}
					.map{|entry| {part: entry.part, part_number: entry.part.current_number, amount: entry.count, comment: entry.comment}}
				pdf = PartPdf.new(@my_parts).header(t('nav.myparts')).table
				send_data pdf.render, filename: "#{I18n.transliterate(t('nav.myparts'))}.pdf", type: "application/pdf"
			end
		end
	end

	# Data of the table. /my_parts.json keeps the kits for comparing part lists.
	def single_parts
		@my_parts = fetch_single_parts
		render :index, formats: :json
	end

	def create
		create_params = my_part_params
		if create_params.has_key? :count and create_params[:count].blank?
			create_params[:count] = 0
		end
		if create_params[:part_ftdb30TicketNumber]
			create_params[:part_id] = Part.find_by_ftdb30TicketNumber(create_params[:part_ftdb30TicketNumber]).id
			create_params.delete(:part_ftdb30TicketNumber)
		end
		@my_part = @user.my_parts.find_by_part_id(create_params[:part_id])
		if @my_part.nil?
			@my_part = @user.my_parts.build(create_params)
			if @my_part.count.nil?
				@my_part.count = 0
			end
		else
			if create_params.has_key? :count
				@my_part.count = create_params[:count]
			end
			if create_params.has_key? :comment
				@my_part.comment = create_params[:comment]
			end
		end

		if @my_part.count == 0 and @my_part.comment.blank?
			@my_part.destroy
		else
			@my_part.save
		end
		render partial: "my_part", locals: {my_part: @my_part}
	end

	private
		def my_part_params
			params.require(:my_part).permit(:count, :part_id, :part_ftdb30TicketNumber, :comment)
		end
end
