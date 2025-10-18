json.array! @attachments do |attachment|
	json.ftdb30TicketNumber attachment&.ftdb30TicketNumber
	json.title attachment&.title
	json.image url_for(attachment.file)
end
