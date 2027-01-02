json.array! @supplement_groups do |link, variants|
	json.kind link.kind
	json.online_only link.online_only
	json.title link.item.part_group.title
	json.revisions do
		json.array! variants do |variant|
			json.partial! 'part', part: variant
			json.attachments do
				json.array! variant.attachments do |attachment|
					json.title attachment.title
					json.path attachment.url
				end
			end
		end
	end
end
