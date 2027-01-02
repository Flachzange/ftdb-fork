# The kits a user entered as owned, without the parts they contain.
class MyKitsController < ApplicationController
	before_action :signed_in_user?

	def index
		category_ids = KitCatalog.root&.all_categories&.map(&:id) || []
		@my_kits = @user.my_parts.where("my_parts.count > 0")
			.joins(part: :part_group).where(part_groups: { category_id: category_ids })
			.includes(part: [:part_group, image: { file_attachment: :blob }])
			.sort_by { |my_kit| [my_kit.part.year || Float::INFINITY, my_kit.part.base_title, my_kit.part_id] }
	end
end
