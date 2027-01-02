# == Schema Information
#
# Table name: part_notes
#
#  id         :integer          not null, primary key
#  part_id    :integer          not null
#  body       :text
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
# Internal note for editors and admins. It is no column of parts, because those
# end up in every saved version and can be used to sort the public list. Saving
# a note does not touch the article either.
class PartNote < ApplicationRecord
	belongs_to :part, inverse_of: :note

	normalizes :body, with: ->(body) { body.strip.presence }
end
