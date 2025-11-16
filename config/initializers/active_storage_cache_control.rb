Rails.application.reloader.to_prepare do
	ActiveStorage::DiskController.class_eval do
		before_action only: [:show] do
			response.set_header('Cache-Control', 'max-age=604800, public')
			response.set_header('Access-Control-Allow-Origin', '*')
		end
	end
end
