require "prawn"
require "open-uri"

class PartPdf
	include Prawn::View
	def initialize(partlist)
		@partlist = partlist
		define_grid(columns: 2, rows: 15, gutter: 0)
		@first_page_row_off = 0
	end

	def document
		@document ||= Prawn::Document.new(page_size: 'A4')
	end

	def header(title)
		grid([0, 0], [0, 1]).bounding_box do
			text title, size: 14, styles: [:bold], valign: :bottom
		end
		@first_page_row_off = 1
		self
	end

	def table
		font "app/assets/fonts/Futura LtCn BT Light.ttf"
		stroke_color '176fc1'
		font_size 8
		row = @first_page_row_off
		column = 0
		page = 0
		margin = 5
		@partlist.each do |entry|
			grid(row, column).bounding_box do
				bounding_box([0, bounds.top], width: bounds.width/9 * 3, height: bounds.height) do
					if entry[:part].image
						Tempfile.open('img', encoding: 'ascii-8bit') do |file|
							imgfile, content_type = begin
								if entry[:part].image.link.nil?
									file.write(entry[:part].image.file.download)
									file.flush
									[file.path, entry[:part].image.file.content_type]
								else
									uri = URI.open(entry[:part].image.url)
									file.write(uri.read)
									file.flush
									[file.path, uri.meta["content-type"]]
								end
							end
							img = imgfile if ["image/jpeg", "image/png"].include? content_type
							img = ImageProcessing::Vips.source(imgfile).convert!("jpg") unless ["image/jpeg", "image/png"].include? content_type
							image img, position: :center, vposition: :center, fit: [bounds.width - 2*margin, bounds.height - 2*margin]
							file.close
							file.unlink
						end
					end
					stroke_bounds
				end
				bounding_box([bounds.width/9 * 3, bounds.top - margin], width: bounds.width/9, height: bounds.height - 2*margin) do
					text entry[:part_number], align: :center, valign: :top
					text "#{entry[:amount]} x", align: :center, valign: :bottom
				end
				bounding_box([bounds.width/9 * 4, bounds.top], width: bounds.width/9 * 5, height: bounds.height) do
					bounding_box([margin, bounds.top - margin], width: bounds.width - 2*margin, height: bounds.height - 2*margin) do
						text entry[:part].part_group.title, valign: :top
						text entry[:comment], valign: :bottom
					end
					stroke_bounds
				end
				stroke_bounds
			end
			row+=1
			if row >= 15
				row=page == 0 ? @first_page_row_off : 0
				column+=1
				if column>=2
					row=0
					column=0
					page+=1
					start_new_page
				end
			end
		end
		return self
	end
end
