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
				let!(:category) { Category.create!(title: 'Components') }
				run_test! do |response|
					expect(response.parsed_body).to contain_exactly(include('id' => category.id, 'title' => category.title))
				end
			end
		end
	end
end
