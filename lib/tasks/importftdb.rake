namespace :db do
	desc "Import ftdb 4.0."

	task :importftdb => :environment do
		require 'open-uri'
		#require 'pry'

		MyPart.destroy_all
		PartHistNumber.destroy_all
		PartListEntry.destroy_all
		Attachment.destroy_all
		Part.destroy_all
		PartGroup.destroy_all
		while Category.count > 0 do
			Category.where.not(id: Category.pluck(:parent_id)).destroy_all
		end

		user = ENV.include?("DBUSER") ? User.find_by_username(ENV['DBUSER']) : nil

		URI.open("https://ft-datenbank.de/categories", "accept" => "application/json") do |f|
			jsoncategories = JSON.parse(f.readlines().join(""))
			# first run without parent_id
			jsoncategories.each do |jsoncategory|
				if !Category.exists?(jsoncategory["id"])
					Category.create!({:id => jsoncategory["id"], :title => SecureRandom.uuid, :sfpartsid => jsoncategory["sfpartsid"], :remarks => jsoncategory["remarks"]})
				end
			end
			# assign parent_id
			jsoncategories.each do |jsoncategory|
				Category.find(jsoncategory["id"]).update!(parent_id: jsoncategory["parent_id"], title: jsoncategory["title"])
			end
		end

		URI.open("https://ft-datenbank.de/parts?include_my_parts=true", "accept" => "application/json", "Cookie" => "_oauth2_proxy=#{ENV['OAUTH2_PROXY']}") do |f|
			jsonparts = JSON.parse(f.readlines().join(""))["content"]
			jsonparts.each do |jsonpart|
				jsonpartgroup = jsonpart["part_group"]
				jsoncategory = jsonpartgroup["category"]
				p "Importing Part #{jsonpart["id"]} (#{jsonpartgroup["title"]})..."
				if !PartGroup.exists?(jsonpartgroup["id"])
					PartGroup.create!({:id => jsonpartgroup["id"], :title => jsonpartgroup["title"], :remarks => jsonpartgroup["remarks"], :weight => jsonpartgroup["weight"], :length => jsonpartgroup["length"], :width => jsonpartgroup["width"], :height => jsonpartgroup["height"], :category => Category.find(jsoncategory["id"])})
				end
				part = Part.create({:id => jsonpart["id"], :part_group => PartGroup.find(jsonpartgroup["id"]), :color1 => jsonpart["color1"], :color2 => jsonpart["color2"], :color3 => jsonpart["color3"], :language => jsonpart["language"], :sfpartsid => jsonpart["sfpartsid"], :remarks => jsonpart["remarks"], :ftdb30TicketNumber => jsonpart["ftdb30TicketNumber"], :bio => jsonpart["bio"], :model_count => jsonpart["model_count"], price: jsonpart["price"]["foreign_price"], price_currency: jsonpart["price"]["foreign_currency"]})
				jsonpart["hist_numbers"].each do |jsonhistnumber|
					histnumber = part.hist_numbers.build({number: jsonhistnumber["number"], year: jsonhistnumber["year"]})
					histnumber.save!(validate: false)
				end

				URI.open("https://ft-datenbank.de/parts/#{jsonpart['id']}/attachments", "accept" => "application/json") do |f|
					jsonattachments = JSON.parse(f.readlines().join(""))
					jsonattachments.each do |jsonattachment|
						attachment = part.attachments.build
						attachment.update(title: jsonattachment["title"])
						uri = URI("https://ft-datenbank.de" + jsonattachment["path"])
						if ENV['IMPORT_LINK_ATTACHMENTS'].blank?
							attachment.file.attach(io: uri.open, filename: File.basename(jsonattachment["path"]))
						else
							attachment.link = uri.to_s
							attachment.save!
						end
						if jsonattachment["path"] == jsonpart["image"]
							part.image = attachment
						end
					end
				end

				if not part.save
					part.save!(validate: false)
				end
				part.create_snapshot!

				if not user.nil? and jsonpart.include?("my_part") && (not jsonpart["my_part"]["count"].blank? or not jsonpart["my_part"]["comment"].blank?)
					MyPart.create!({user: user, part: part, count: jsonpart["my_part"]["count"], comment: jsonpart["my_part"]["comment"]})
					#binding.pry
				end
			end

			jsonparts.each do |jsonpart|
				jsonpartgroup = jsonpart["part_group"]
				p "Importing Partlist #{jsonpart["id"]} (#{jsonpartgroup["title"]})..."
				part = Part.find(jsonpart['id'])
				URI.open("https://ft-datenbank.de/parts/#{jsonpart['id']}/partlist", "accept" => "application/json") do |f|
					jsonpartlist = JSON.parse(f.readlines().join(""))
					jsonpartlist.each do |jsonentry|
						entry = PartListEntry.create({part: part, item: Part.find(jsonentry['id']), amount: jsonentry['amount']})
						if not entry.save
							entry.valid?
							entry.save!(validate: false)
						end
					end
				end
				if not part.save
					part.save!(validate: false)
				end
				part.create_snapshot!
			end
		end

		ActiveRecord::Base.connection.tables.each do |t|
			ActiveRecord::Base.connection.reset_sequence!(t, :id)
		end
	end
end

