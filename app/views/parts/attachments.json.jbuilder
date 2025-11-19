json.array! @attachments do |attachment|
	json.ftdb30TicketNumber attachment&.ftdb30TicketNumber
	json.title attachment&.title
	json.path attachment.url
end
