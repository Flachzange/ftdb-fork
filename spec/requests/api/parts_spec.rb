require 'swagger_helper'

RSpec.describe 'api/parts', type: :request do
	path '/parts' do
		get 'Searches for parts' do
			tags 'Parts'
			operationId 'searchParts'
			description 'Returns various information of a fischertechnik part or kit'
			produces 'application/json'
			parameter name: :searchtext, in: :query, type: :string, description: "Search for name or number of the part or kit."
			parameter name: :searchcolums, in: :query, type: :string, description: "Columns to search in as json array", example: "[part_group.title, current_number]"
			parameter name: :filters, in: :query, type: :string, description: "Pass filters as json object {fieldname: 'value to filter for'}"
			parameter name: :category, in: :query, type: :integer, description: "Category id to filter for"
			parameter name: :include_my_parts, in: :query, type: :boolean, description: "When _oauth2_proxy Cookie is sent and this parameter is true the user part count and comment is included. Defaults to false"
			parameter name: :page, in: :query, type: :string
			parameter name: :changedateFrom, in: :query, type: :string, description: "Only parts which were updated after ISO time string", example: "2025-10-31T09:00:00.000Z"
			parameter name: :size, in: :query, type: :string, example: "100"
			parameter name: :sortBy, in: :query, type: :string, description: "Comma separated list of fields"
			parameter name: :sortAsc, in: :query, type: :string, description: "'true' for asc, 'false' for desc. Default unsorted. Comma separated."

			response '200', 'found' do
				schema type: :object,
					properties: {
						content: {
							type: :array,
							items: { '$ref' => '#/components/schemas/part' }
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
		get 'Retrieves list of parts of a kit and their amount' do
			tags 'Parts'
			operationId 'getPartPartlist'
			description 'Returns the partlist of a fischertechnik kit of the given id'
			produces 'application/json'
			parameter name: :id, in: :path, type: :string, description: "id of kit"

			response '200', 'found' do
				schema type: :array, items: {allOf: [ {'$ref' => '#/components/schemas/part'}, { type: :object, properties: {amount: {type: :integer, description: "How many of this item the kit has"}}} ] }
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
			operationId 'getPartVariants'
			description 'Returns variants of a fischertechnik part of the given id'
			produces 'application/json'
			parameter name: :id, in: :path, type: :string, description: "id of part"

			response '200', 'found' do
				schema type: :array, items: { '$ref' => '#/components/schemas/part' }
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
		get 'Retrieves kits this part is contained in and their quantity' do
			tags 'Parts'
			operationId 'getPartContained'
			description 'Returns fischertechnik kits the part of the given id is contained in'
			produces 'application/json'
			parameter name: :id, in: :path, type: :string, description: "id of part"

			response '200', 'found' do
				schema type: :array, items: {allOf: [ {'$ref' => '#/components/schemas/part'}, { type: :object, properties: {amount: {type: :integer, description: "How many times this part is contained per kit"}}} ] }
				let(:id) { Part.create!({current_number: "1234", part_group: PartGroup.create({title: "Group1"})}).id }
				run_test!
			end

			response '404', 'not found' do
				let(:id) { -1 }
				run_test!
			end
		end
	end

	path '/parts/{id}/attachments' do
		get 'Retrieves attachments of a fischertechnik part' do
			tags 'Parts'
			operationId 'getPartAttachments'
			description 'Returns attachments of the fischertechnik part with the given id'
			produces 'application/json'
			parameter name: :id, in: :path, type: :string, description: "id of part"

			response '200', 'found' do
				schema type: :array, items: {'$ref' => '#/components/schemas/attachment'}
				let(:id) { Attachment.create! }
				run_test!
			end

			response '404', 'not found' do
				let(:id) { -1 }
				run_test!
			end
		end
	end
end
