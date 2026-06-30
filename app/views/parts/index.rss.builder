xml.instruct! :xml, version: "1.0"
xml.rss version: "2.0", "xmlns:atom": "http://www.w3.org/2005/Atom" do
	xml.channel do
		xml.title "ft-Datenbank"
		xml.description "Aktualisierungen"
		xml.link root_url
		xml.language "de"
		xml.atom :link, href: parts_url(format: "rss"), rel: "self", type: "application/rss+xml"

		@parts.each do |part|
			prev = part.snapshots.where("created_at < ?", part.updated_at - 1.hour).last
			diffs = [] if prev.nil?
			diffs = ActiveSnapshot::Snapshot.diff(prev, part) unless prev.nil?

			changes = []
			diffs.each do |diff|
				if diff[:action] == :update || diff[:action] == :create
					if diff[:item_type] == "Part"
						diff[:changes].except!(:created_at, :updated_at, :image_id).each do |field, change|
							old, new = change
							changes.push "<li>#{t(field, scope: :part)}: #{new}</li>"
						end
					elsif diff[:item_type] == "Attachment"
						old, new = diff[:changes][:title]
						changes.push "<li>#{t(:file, scope: :attachment)}: #{new}</li>"
					end
				elsif diff[:action] == :destroy
					if diff[:item_type] == "Attachment"
						old, new = diff[:changes][:title]
						changes.push "<li>#{t('flash.destroy', name: t(:file, scope: :attachment))}: #{old}</li>"
					end
				end
			end

			if changes.length > 0
				xml.item do
					xml.title part.title
					xml.description do
						xml.text! "<ul>"
						changes.each do |change|
							xml.text! change
						end
						xml.text! "</ul>"
					end
					xml.enclosure url: rails_blob_url(part.image&.file), type: part.image&.file&.content_type.presence || "application/octet-stream", length: part.image&.file&.byte_size || 0 if part.image&.file&.attached?
					xml.enclosure url: part.image.url, type: part.image&.file&.content_type.presence || "application/octet-stream", length: part.image&.file&.byte_size || 0 unless part.image&.link.blank?
					xml.pubDate part.updated_at.rfc822
					xml.link part_url(part)
					xml.guid part.cache_key_with_version, isPermaLink: false
				end
			end
		end
	end
end
