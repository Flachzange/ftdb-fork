class MyPartsController < ApplicationController
	include ApplicationHelper
	before_action :signed_in_user?,  only: [:create]

	def index
		@my_parts = get_user&.my_parts
	end

	def create
		create_params = my_part_params
		if create_params[:part_ftdb30TicketNumber]
			create_params[:part_id] = Part.find_by_ftdb30TicketNumber(create_params[:part_ftdb30TicketNumber]).id
			create_params.delete(:part_ftdb30TicketNumber)
		end
		@my_part = get_user.my_parts.build(create_params)

		@my_part.save
		render partial: "my_part", locals: {my_part: @my_part}
	end

	private
		def my_part_params
			params.require(:my_part).permit(:count, :part_id, :part_ftdb30TicketNumber)
		end
end
