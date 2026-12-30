xml.instruct! :xml, version: "1.0"
xml.rss version: "2.0", "xmlns:atom": "http://www.w3.org/2005/Atom" do
	xml.channel do
		xml.title "ft-Datenbank"
		xml.description "Aktualisierungen"
		xml.link root_url
		xml.language "de"
		xml.atom :link, href: parts_url(format: "rss"), rel: "self", type: "application/rss+xml"

		@parts.each do |part|
      unless history_allowed?
        xml.item do
          xml.title part.title
          xml.link part_url(part)
          xml.pubDate part.updated_at.rfc822
          xml.guid part.cache_key_with_version, isPermaLink: false
        end
        next
      end
			prev = part.snapshots.where("created_at < ?", part.updated_at - 1.hour).last
			diffs = [] if prev.nil?
			diffs = ActiveSnapshot::Snapshot.diff(prev, part) unless prev.nil?

			changes = format_diff(prev, part)

			if changes.length > 0
				xml.item do
					xml.title part.title
					xml.description do
						xml.text! "<table border=1 style='table-layout: fixed; width: 100%;'>"
						changes.each do |change|
							xml.text! "<tr>"
								xml.text! "<td>"
									xml.text! t(change[:field], scope: :part, default: change[:field].to_s)
								xml.text! "</td>"
								xml.text! "<td>"
									xml.text! change[:old].to_s
								xml.text! "</td>"
								xml.text! "<td>"
									xml.text! change[:new].to_s
								xml.text! "</td>"
							xml.text! "</tr>"
						end
						xml.text! "</table>"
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
