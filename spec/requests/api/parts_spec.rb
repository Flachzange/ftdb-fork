require 'swagger_helper'

RSpec.describe 'api/parts', type: :request do
	let(:category_record) { Category.create!(title: 'Components') }
	let(:group) { PartGroup.create!(title: 'Block', category: category_record) }
	let(:part) { Part.create!(part_group: group) }
	let(:kit) { Part.create!(part_group: PartGroup.create!(title: 'Kit', category: category_record)) }

	path '/parts' do
		get 'Searches for parts' do
			tags 'Parts'
			operationId 'searchParts'
			description 'Returns various information of a fischertechnik part or kit'
			produces 'application/json'
			parameter name: :searchtext, in: :query, required: false, type: :string, description: "Search for name or number of the part or kit."
			parameter name: :searchcolums, in: :query, required: false, type: :string, description: "Columns to search in as json array", example: "[part_group.title, current_number]"
			parameter name: :filters, in: :query, required: false, type: :string, description: "Pass filters as json object {fieldname: 'value to filter for'}"
			parameter name: :category, in: :query, required: false, type: :integer, description: "Category id to filter for"
			parameter name: :include_my_parts, in: :query, required: false, type: :boolean, description: "When _oauth2_proxy Cookie is sent and this parameter is true the user part count and comment is included. Defaults to false"
			parameter name: :page, in: :query, required: false, type: :string
			parameter name: :changedateFrom, in: :query, required: false, type: :string, description: "Only parts which were updated after ISO time string", example: "2025-10-31T09:00:00.000Z"
			parameter name: :size, in: :query, required: false, type: :string, example: "100"
			parameter name: :sortBy, in: :query, required: false, type: :string, description: "Comma separated list of fields"
			parameter name: :sortAsc, in: :query, required: false, type: :string, description: "'true' for asc, 'false' for desc. Default unsorted. Comma separated."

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

				let(:searchtext) { 'Block' }
				before do
					part
					kit
				end
				run_test! do |response|
					expect(response.parsed_body.fetch('totalElements')).to eq(1)
					expect(response.parsed_body.fetch('content').pluck('id')).to eq([part.id])
				end
			end
		end
	end

	path '/parts/{id}/partlist' do
		get 'Retrieves list of parts of a kit and their amount' do
			tags 'Parts'
			operationId 'getPartPartlist'
			description 'Returns the content of a fischertechnik kit of the given id'
			produces 'application/json'
			parameter name: :id, in: :path, type: :string, description: "id of kit"

			response '200', 'found' do
				schema type: :array, items: {allOf: [ {'$ref' => '#/components/schemas/part'}, { type: :object, properties: {amount: {type: :integer, description: "How many of this item the kit has"}}} ] }
				let(:id) { kit.id }
				before { PartListEntry.create!(part: kit, item: part, amount: 3) }
				run_test! do |response|
					expect(response.parsed_body).to contain_exactly(include('id' => part.id, 'amount' => 3))
				end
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
				let(:id) { part.id }
				let!(:variant) { Part.create!(part_group: group, bio: true) }
				run_test! do |response|
					expect(response.parsed_body.pluck('id')).to contain_exactly(part.id, variant.id)
				end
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
				let(:id) { part.id }
				before { PartListEntry.create!(part: kit, item: part, amount: 3) }
				run_test! do |response|
					expect(response.parsed_body).to contain_exactly(include('id' => kit.id, 'amount' => 3))
				end
			end

			response '404', 'not found' do
				let(:id) { -1 }
				run_test!
			end
		end
	end

	path '/parts/{id}/supplements' do
		get 'Retrieves instructions and other enclosures of a kit' do
			tags 'Parts'
			operationId 'getPartSupplements'
			description 'Returns the documents assigned to the kit of the given id with all their revisions'
			produces 'application/json'
			parameter name: :id, in: :path, type: :string, description: "id of kit"

			response '200', 'found' do
				schema type: :array, items: {'$ref' => '#/components/schemas/supplement'}
				let(:id) { kit.id }
				before { PartSupplement.create!(part: kit, item: part, online_only: true) }
				run_test! do |response|
					expect(response.parsed_body).to contain_exactly(include('kind' => 'instruction', 'online_only' => true, 'revisions' => [include('id' => part.id)]))
				end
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
				let(:id) { part.id }
				before { Attachment.create!(part: part, title: 'Manual', link: 'https://example.test/manual.pdf') }
				run_test! do |response|
					expect(response.parsed_body).to contain_exactly(include('title' => 'Manual', 'path' => 'https://example.test/manual.pdf'))
				end
			end

			response '404', 'not found' do
				let(:id) { -1 }
				run_test!
			end
		end
	end
end
