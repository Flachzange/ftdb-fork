# frozen_string_literal: true

require 'rails_helper'

RSpec.configure do |config|
	# Specify a root folder where Swagger JSON files are generated
	# NOTE: If you're using the rswag-api to serve API descriptions, you'll need
	# to ensure that it's configured to serve Swagger from the same folder
	config.openapi_root = Rails.root.join('swagger').to_s

	# Define one or more Swagger documents and provide global metadata for each one
	# When you run the 'rswag:specs:swaggerize' rake task, the complete Swagger will
	# be generated at the provided relative path under openapi_root
	# By default, the operations defined in spec files are added to the first
	# document below. You can override this behavior by adding a openapi_spec tag to the
	# the root example_group in your specs, e.g. describe '...', openapi_spec: 'v2/swagger.json'
	config.openapi_specs = {
		'v1/swagger.yaml' => {
			openapi: '3.0.1',
			info: {
				title: 'API V1',
				version: 'v1'
			},
			paths: {},
			servers: [
				{
					url: '{defaultHost}',
					variables: {
						defaultHost: {
							default: 'https://ft-datenbank.de'
						}
					}
				}
			],
			components: {
				schemas: {
					part: {
						type: :object,
						properties: {
							id: { type: :integer },
							current_number: { type: :string, nullable: true, example: "123456", description: "The part number as of today" },
							color1: { type: :string, nullable: true, example: "black" },
							color2: { type: :string, nullable: true, example: "red" },
							color3: { type: :string, nullable: true, example: "" },
							colors: { type: :array, items: { type: 'string', example: "black" }, description: "Color of the part" },
							bio: { type: :boolean, example: false, description: "true if bio material" },
							language: { type: :string, nullable: true, example: "de" },
							year: { type: :integer, nullable: true, example: 1990, description: "The year the part was first produced in" },
							sfpartsid: { type: :string, nullable: true, example: "" },
							changedate: { type: :string, example: "2024-12-07T09:47:22.599Z" },
							hist_numbers: { type: :array, items: { '$ref' => '#/components/schemas/hist_number' } },
							prod_periods: { type: :array, items: { '$ref' => '#/components/schemas/prod_period' } },
							base_title: { type: :string, description: "Variant name or group name without suffixes" },
							alternative_title: { type: :string, nullable: true, description: "Optional variant name" },
							remarks: { type: :string, nullable: true, example: "", description: "remarks unique to this variant" },
							part_group: { '$ref' => '#/components/schemas/part_group' },
							ftdb30TicketNumber: { type: :integer, nullable: true, example: 1234 },
							image: { type: :string, example: "path/to/image", description: "Path to the image relative to the host" },
							model_count: { type: :number, nullable: true },
							inlay: { type: :string, nullable: true, enum: [*Part::INLAYS, nil], description: "Inlay of the box, null if unknown" },
							english_title: { type: :string, nullable: true, description: "English name that applies to this variant" },
							weight: { type: :number, nullable: true, description: "Weight that applies to this variant" },
							length: { type: :number, nullable: true },
							width: { type: :number, nullable: true },
							height: { type: :number, nullable: true },
							price: {type: :object, properties: {
								foreign_price: {type: :number, nullable: true, example: 1.23, description: "Price in foreign currency"},
								foreign_currency: {type: :string, nullable: true, example: "EUR"},
								base_price: {type: :number, nullable: true, example: 1.23, description: "Price in base currency (EUR)"}
							}},
							my_part: { '$ref' => '#/components/schemas/my_part' }
						},
						required: [ 'id' ]
					},
					category: {
						type: :object,
						properties: {
							id: { type: :integer },
							title: { type: :string, example: "Einzelteile" },
							sfpartsid: { type: :string, nullable: true, example: "" },
							remarks: { type: :string, nullable: true, example: "" },
							parent_id: { type: :integer, nullable: true },
						},
						required: [ 'id', 'title' ]
					},
					hist_number: {
						type: 'object',
						properties: {
							number: { type: :string, example: "123456" },
							year: { type: :integer, example: 1990 },
						},
						required: [ 'year' ]
					},
					prod_period: {
						type: 'object',
						properties: {
							from: { type: :integer, example: 1990 },
							until: { type: :integer, example: 1990 },
						},
						required: [ 'year' ]
					},
					part_group: {
						type: :object, properties: {
							title: { type: :string, example: "Baustein 30", description: "name of part" },
							english_title: { type: :string, nullable: true, description: "English name of all variants" },
							inlay: { type: :string, nullable: true, enum: [*Part::INLAYS, nil], description: "Inlay shared by all variants" },
							remarks: { type: :string, nullable: true, example: "", description: "remarks shared by all variants" },
							weight: { type: :number, nullable: true, description: "weight of part" },
							length: { type: :number, nullable: true, description: "length of part" },
							width: { type: :number, nullable: true, description: "width of part" },
							height: { type: :number, nullable: true, description: "height of part" },
							category: { '$ref' => '#/components/schemas/category' }
						},
						required: [ 'title' ]
					},
					my_part: {
						type: :object, properties: {
							count: { type: :number, example: "4" },
							comment: { type: :string, example: "Locker 1 Slot 4" },
						},
						description: "Own inventory, only included if login cookie is provided."
					},
					supplement: {
						type: :object, properties: {
							kind: { type: :string, enum: PartSupplement::KINDS, description: "instruction and additional are building instructions, the others are further enclosures" },
							online_only: { type: :boolean, description: "true if the document was never printed" },
							title: { type: :string, description: "Name of the document" },
							revisions: { type: :array, description: "All revisions and languages, newest first", items: {allOf: [ {'$ref' => '#/components/schemas/part'}, { type: :object, properties: { attachments: { type: :array, items: {'$ref' => '#/components/schemas/attachment'} } } } ] } },
						},
						required: [ 'kind', 'online_only', 'title', 'revisions' ]
					},
					attachment: {
						type: :object, properties: {
							title: { type: :string, example: "CAD-Zeichnung oder älteres Foto eines Bauteils" },
							ftdb30TicketNumber: { type: :string, nullable: true  },
							path: { type: :string },
						},
						required: [ 'title', 'path' ]
					},
				}
			},
		}
	}

	# Specify the format of the output Swagger file when running 'rswag:specs:swaggerize'.
	# The openapi_specs configuration option has the filename including format in
	# the key, this may want to be changed to avoid putting yaml in json files.
	# Defaults to json. Accepts ':json' and ':yaml'.
	config.openapi_format = :yaml
end
