# == Schema Information
#
# Table name: my_parts
#
#  id         :integer          not null, primary key
#  user_id    :integer
#  part_id    :integer
#  count      :integer
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  comment    :string
#
require 'rails_helper'

RSpec.describe MyPart, type: :model do
  pending "add some examples to (or delete) #{__FILE__}"
end
