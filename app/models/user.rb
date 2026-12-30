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
  has_secure_password validations: false, reset_token: false
  scope :local_accounts, -> { where(auth_provider: "local") }
  scope :active_admins, -> { local_accounts.where(group: GROUPS.index(:admin), disabled: false) }
  validates :auth_provider, inclusion: { in: %w[oauth local] }
  with_options if: -> { auth_provider == "local" } do
    before_validation { self.username = self.class.normalize_login(username) }
    validates :username, format: { with: /\A[a-z0-9][a-z0-9_.-]{1,63}\z/ },
      uniqueness: { scope: :auth_provider }
    validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 254 }
    validates :password_digest, presence: true
    validates :password, length: { minimum: 15 }, confirmation: true, if: :password
    validate do
      errors.add(:password, "maximal 72 Bytes") if password && password.bytesize > 72
    end
    before_update do
      if will_save_change_to_password_digest? || will_save_change_to_disabled? || will_save_change_to_group?
        self.session_version += 1
      end
    end
  end

  def self.normalize_login(value)
    value.to_s.strip.downcase
  end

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
