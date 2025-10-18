json.array! @attachments do |attachment|
	json.ftdb30TicketNumber attachment&.ftdb30TicketNumber
	json.title attachment&.title
	json.path url_for(attachment.file)
end
