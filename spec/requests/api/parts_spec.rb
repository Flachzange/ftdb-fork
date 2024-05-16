require 'swagger_helper'

RSpec.describe 'api/parts', type: :request do
	path '/parts' do
		get 'Retrieves parts' do
			tags 'Parts'
			produces 'application/json'

			response '200', 'found' do
				schema type: :object,
					properties: {
						content: {
							type: :array,
							items: {
								type: :object,
								properties: {
									id: { type: :integer },
									current_number: { type: :string },
									color1: { type: :string },
									color2: { type: :string },
									colors: { type: :array, items: { type: 'string' } },
									language: { type: :string },
									sfpartsid: { type: :string },
									hist_numbers: { type: :array, items: { type: 'object',
										properties: {
											number: { type: :string },
											year: { type: :integer },
										}
									}},
									remarks: { type: :string },
									part_group: { type: :object, properties: {
										title: { type: :string },
										remarks: { type: :string },
										weight: { type: :number },
										category: { type: :object, properties: {
											full_title: { type: :string },
										}}
									}},
									required: [ 'id' ]
								}
							}
						},
						totalElements: {type: :integer},
					},
					required: [ 'totalElements', 'content' ]

				run_test!
			end

			response '404', 'not found' do
				let(:id) { 'invalid' }
				run_test!
			end
		end
	end
end
