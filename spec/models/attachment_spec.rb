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
#  link               :string
#
require 'rails_helper'

RSpec.describe Attachment, type: :model do
  pending "add some examples to (or delete) #{__FILE__}"
end
