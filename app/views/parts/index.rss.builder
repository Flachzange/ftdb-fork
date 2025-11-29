xml.instruct! :xml, version: "1.0"
xml.rss version: "2.0", "xmlns:atom": "http://www.w3.org/2005/Atom" do
	xml.channel do
		xml.title "ft-Datenbank"
		xml.description "Aktualisierungen"
		xml.link root_url
		xml.language "de"
		xml.atom :link, href: parts_url(format: "rss"), rel: "self", type: "application/rss+xml"

		@parts.each do |part|
			xml.item do
				xml.title part.title
				xml.description ApplicationController.helpers.strip_tags(part.remarks.presence || part.part_group.remarks.presence || part.part_group.category.full_title)
				xml.enclosure url: rails_blob_url(part.image&.file), type: part.image&.file&.content_type.presence || "application/octet-stream", length: part.image&.file&.byte_size || 0 if part.image&.file&.attached?
				xml.enclosure url: part.image.url, type: part.image&.file&.content_type.presence || "application/octet-stream", length: part.image&.file&.byte_size || 0 unless part.image&.link.blank?
				xml.pubDate part.updated_at.rfc822
				xml.link part_url(part)
				xml.guid part.cache_key_with_version, isPermaLink: false
			end
		end
	end
end
