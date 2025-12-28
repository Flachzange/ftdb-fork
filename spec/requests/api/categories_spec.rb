require 'swagger_helper'

RSpec.describe 'api/categories', type: :request do
	path '/categories' do
		get 'Retrieves categories' do
			tags 'Categories'
			operationId 'getCategories'
			produces 'application/json'

			response '200', 'found' do
				schema type: :array,
					items: { '$ref' => '#/components/schemas/category' }
				run_test!
			end
		end
	end
end
