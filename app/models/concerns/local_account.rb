module LocalAccount
  extend ActiveSupport::Concern

  included do
    has_secure_password validations: false, reset_token: false
    scope :local_accounts, -> { where(auth_provider: "local") }
    scope :active_admins, -> { local_accounts.where(group: User::GROUPS.index(:admin), disabled: false) }
    validates :auth_provider, inclusion: { in: %w[oauth local] }
    with_options if: -> { auth_provider == "local" } do
      before_validation { self.username = self.class.normalize_login(username) }
      validates :username, format: { with: /\A[a-z0-9][a-z0-9_.-]{1,63}\z/ },
        uniqueness: { scope: :auth_provider }
      validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, length: { maximum: 254 }
      validates :password_digest, presence: true
      validates :password, length: { minimum: 15 }, confirmation: true, if: :password
      validate do
        errors.add(:password, :too_long, count: 72) if password && password.bytesize > 72
      end
      before_update do
        if will_save_change_to_password_digest? || will_save_change_to_disabled? || will_save_change_to_group?
          self.session_version += 1
        end
      end
    end
  end

  class_methods do
    def normalize_login(value)
      value.to_s.strip.downcase
    end
  end

  def local_validation_messages
    errors.map do |error|
      key = case error.attribute
            when :username then error.type == :taken ? :taken : :username_hint
            when :email then :invalid_email
            when :group then :invalid_role
            when :password_confirmation then :mismatch
            when :password, :password_digest then :password_rules
            end
      key ? I18n.t(key, scope: :local_auth) : error.full_message
    end.uniq
  end
end
