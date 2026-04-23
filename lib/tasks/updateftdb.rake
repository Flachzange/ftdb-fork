namespace :db do
	desc "Update ftdb 4.0."

	task :updateftdb => :environment do
		require 'open-uri'

		def update_category(jsoncategory, jsoncategories)
			cat = nil
			if Category.exists?(jsoncategory["id"])
				cat = Category.find(jsoncategory["id"])
			else
				cat = Category.create({id: jsoncategory["id"], sfpartsid: jsoncategory["sfpartsid"]})
			end
			if not jsoncategory["parent_id"].nil? and not Category.exists?(jsoncategory["parent_id"])
				update_category(jsoncategories.select{ |jc| jc["id"] == jsoncategory["parent_id"]}.first, jsoncategories)
			end
			cat.update!({parent_id: jsoncategory["parent_id"], title: jsoncategory["title"], remarks: jsoncategory["remarks"]})
		end

		def update_part(jsonpart, jsonparts)
			jsonpartgroup = jsonpart["part_group"]
			jsoncategory = jsonpartgroup["category"]
			part = nil
			if Category.exists? jsoncategory["id"]
			end
			if Part.exists? jsonpart["id"]
				part = Part.find(jsonpart["id"]) if Part.exists? jsonpart["id"]
			else
				if !PartGroup.exists?(jsonpartgroup["id"])
					PartGroup.create!({:id => jsonpartgroup["id"], :title => jsonpartgroup["title"], :remarks => jsonpartgroup["remarks"], :weight => jsonpartgroup["weight"], :length => jsonpartgroup["length"], :width => jsonpartgroup["width"], :height => jsonpartgroup["height"], :category => Category.find(jsoncategory["id"])})
				end
				part = Part.create({id: jsonpart["id"], part_group: PartGroup.find(jsonpartgroup["id"])})
			end
			p "Updating #{jsonpart["id"]}.."

			if part.part_group.id != jsonpartgroup["id"]
				part.update!(part_group_id: jsonpartgroup["id"]) # Move
			end
			part.update!({color1: jsonpart["color1"], color2: jsonpart["color2"], color3: jsonpart["color3"], language: jsonpart["language"], remarks: jsonpart["remarks"], bio: jsonpart["bio"], model_count: jsonpart["model_count"], price: jsonpart["price"]["foreign_price"], price_currency: jsonpart["price"]["foreign_currency"],
				part_group_attributes: {id: jsonpartgroup["id"], title: jsonpartgroup["title"], weight: jsonpartgroup["weight"], remarks: jsonpartgroup["remarks"], category_id: jsonpartgroup["category"]["id"], length: jsonpartgroup["length"], width: jsonpartgroup["width"], height: jsonpartgroup["height"]}
			})

			# delete no longer existing
			upstream_hist_numbers = jsonpart["hist_numbers"].map{|jhn| {number: jhn["number"], year: jhn["year"]}}
			part.hist_numbers.each do |hn|
				hn.destroy! unless upstream_hist_numbers.include?({number: hn[:number], year: hn[:year]})
			end
			# add new ones
			saved_hist_numbers = part.hist_numbers.map {|hn| {number: hn[:number], year: hn[:year]}}
			upstream_hist_numbers.each do |hn|
				unless saved_hist_numbers.include? hn
					histnumber = part.hist_numbers.build({number: hn[:number], year: hn[:year]})
					histnumber.save!
				end
			end

			URI.open("https://ft-datenbank.de/parts/#{part.id}/partlist", "accept" => "application/json") do |f|
				jsonpartlist = JSON.parse(f.readlines().join(""))

				# delete no longer existing
				upstream_part_list = jsonpartlist.map {|pl| {item_id: pl["id"], amount: pl["amount"]}}
				part.part_list.each do |pl|
					pl.destroy! unless upstream_part_list.include?({item_id: pl.item.id, amount: pl.amount})
				end

				# add new ones
				saved_part_list = part.part_list.map { |pl| {item_id: pl.item.id, amount: pl.amount}}
				upstream_part_list.each do |pl|
					unless saved_part_list.include? pl
						if not Part.exists? pl[:item_id]
							update_part(jsonparts.select{ |jp| jp["id"] == pl[:item_id]}.first, jsonparts)
						end
						entry = part.part_list.build({item_id: pl[:item_id], amount: pl[:amount]})
						entry.save!
					end
				end
			end

			URI.open("https://ft-datenbank.de/parts/#{part.id}/attachments", "accept" => "application/json") do |f|
				jsonattachments = JSON.parse(f.readlines().join(""))

				# delete no longer existing
				part.attachments.each do |att|
					att.destroy! unless jsonattachments.map{|a| a["path"]}.include?(att.link)
				end

				# add new ones
				jsonattachments.each do |att|
					uri = URI("https://ft-datenbank.de" + att["path"]).to_s
					savedatt = part.attachments.where(link: uri)
					unless savedatt.presence
						attachment = part.attachments.build({title: att["title"], link: uri})
						attachment.save!
						savedatt = [attachment]
					end
					if att["path"] == jsonpart["image"]
						part.image = savedatt[0]
						part.save!
					end
				end
			end

			part.create_snapshot!
		end

		last_update = DateTime.new
		now = DateTime.now
		if Rails.root.join("tmp/last-update.txt").exist?
			last_update = DateTime.parse(File.read(Rails.root.join("tmp/last-update.txt")))
		end

		URI.open("https://ft-datenbank.de/categories", "accept" => "application/json") do |f|
			jsoncategories = JSON.parse(f.readlines().join(""))
			jsoncategories.each do |jsoncategory|
				update_category(jsoncategory, jsoncategories)
			end
		end

		URI.open("https://ft-datenbank.de/parts?#{URI.encode_www_form([["changedateFrom", last_update.to_s]])}", "accept" => "application/json") do |f|
			jsonparts = JSON.parse(f.readlines().join(""))["content"]
			jsonparts.each do |jsonpart|
				update_part(jsonpart, jsonparts)
			end
		end

		# cleanup
		PartGroup.includes(:variants).where(variants: {part_group_id: nil}).destroy_all

		File.write(Rails.root.join("tmp/last-update.txt"), now.to_s)
	end
end
