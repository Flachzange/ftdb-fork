# == Schema Information
#
# Table name: prod_periods
#
#  id         :integer          not null, primary key
#  part_id    :integer
#  from       :integer
#  until      :integer
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
require 'rails_helper'

RSpec.describe ProdPeriod, type: :model do
  pending "add some examples to (or delete) #{__FILE__}"
end
