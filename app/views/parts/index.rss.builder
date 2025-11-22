xml.instruct! :xml, version: "1.0"
xml.rss version: "2.0" do
	xml.channel do
		xml.title "ft-Datenbank"
		xml.description "Aktualisierungen"
		xml.link root_path
		xml.language "de"

		@parts.each do |part|
			xml.item do
				xml.title part.title
				xml.description ApplicationController.helpers.strip_tags(part.remarks.presence || part.part_group.remarks.presence || part.part_group.category.full_title)
				xml.enclosure url: part.image&.url, type: part.image&.file&.content_type
				xml.pubDate part.updated_at.rfc822
				xml.link part_url(part)
				xml.guid part.cache_key_with_version
			end
		end
	end
end
