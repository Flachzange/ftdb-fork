require 'swagger_helper'

RSpec.describe 'api/parts', type: :request do
	partModel = {
		type: :object,
		properties: {
			id: { type: :integer },
			current_number: { type: :string },
			color1: { type: :string },
			color2: { type: :string },
			color3: { type: :string },
			colors: { type: :array, items: { type: 'string' } },
			language: { type: :string },
			year: { type: :integer },
			sfpartsid: { type: :string },
			changedate: { type: :string },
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
				length: { type: :number },
				category: { type: :object, properties: {
					id: { type: :integer },
					full_title: { type: :string },
					sfpartsid: { type: :string },
				}}
			}},
			required: [ 'id' ]
		}
	}

	path '/parts' do
		get 'Retrieves parts' do
			tags 'Parts'
			produces 'application/json'
			parameter name: :searchtext, in: :query, type: :string
			parameter name: :searchcolums, in: :query, type: :string, description: "Columns to search in as json array"
			parameter name: :filters, in: :query, type: :string, description: "Pass filters as json object {fieldname: 'value to filter for'}"
			parameter name: :category, in: :query, type: :integer, description: "Category id to filter for"
			parameter name: :page, in: :query, type: :string
			parameter name: :size, in: :query, type: :string
			parameter name: :sortBy0, in: :query, type: :string
			parameter name: :sortAsc0, in: :query, type: :string, description: "'false' for desc, default 'true'"

			response '200', 'found' do
				schema type: :object,
					properties: {
						content: {
							type: :array,
							items: partModel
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

	path '/parts/{id}/partlist' do
		model = partModel.clone
		model[:properties] = model[:properties].merge({amount: {type: :integer}})
		get 'Retrieves list of parts of a kit' do
			tags 'Parts'
			produces 'application/json'
			parameter name: :id, in: :path, type: :string

			response '200', 'found' do
				schema type: :array, items: model
				let(:id) { Part.create!({current_number: "1234", part_group: PartGroup.create({title: "Group1"})}).id }
				run_test!
			end

			response '404', 'not found' do
				let(:id) { -1 }
				run_test!
			end
		end
	end

	path '/parts/{id}/variants' do
		get 'Retrieves variants of a part' do
			tags 'Parts'
			produces 'application/json'
			parameter name: :id, in: :path, type: :string

			response '200', 'found' do
				schema type: :array, items: partModel
				let(:id) { Part.create!({current_number: "1234", part_group: PartGroup.create({title: "Group1"})}).id }
				run_test!
			end

			response '404', 'not found' do
				let(:id) { -1 }
				run_test!
			end
		end
	end

	path '/parts/{id}/contained' do
		model = partModel.clone
		model[:properties] = model[:properties].merge({amount: {type: :integer}})
		get 'Retrieves kits this part is contained in' do
			tags 'Parts'
			produces 'application/json'
			parameter name: :id, in: :path, type: :string

			response '200', 'found' do
				schema type: :array, items: model
				let(:id) { Part.create!({current_number: "1234", part_group: PartGroup.create({title: "Group1"})}).id }
				run_test!
			end

			response '404', 'not found' do
				let(:id) { -1 }
				run_test!
			end
		end
	end
end
