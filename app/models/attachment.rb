# == Schema Information
#
# Table name: attachments
#
#  id                 :integer          not null, primary key
#  part_id            :integer
#  ftdb30TicketNumber :string
#  title              :string
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#
class Attachment < ApplicationRecord
  belongs_to :part
  has_one_attached :file
end
