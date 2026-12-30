# == Schema Information
#
# Table name: users
#
#  id         :integer          not null, primary key
#  auth_provider   :string
#  email           :string
#  password_digest :string
#  disabled        :boolean
#  session_version :integer
#  last_login_at   :datetime
#  username   :string
#  group      :integer
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
class User < ApplicationRecord
  GROUPS = [:user, :editor, :admin].freeze
  include LocalAccount

	has_many :my_parts
	has_many :parts, through: :my_parts

	validates :username, presence: true
	validates :group, presence: true

	def group
		GROUPS[read_attribute(:group)]
	end

	def group= (value)
		write_attribute(:group, GROUPS.map(&:to_s).index(value.to_s))
	end
end
