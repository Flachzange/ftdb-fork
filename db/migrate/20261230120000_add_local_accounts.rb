class AddLocalAccounts < ActiveRecord::Migration[7.2]
  def change
    add_column :users, :auth_provider, :string, null: false, default: "oauth"
    add_column :users, :email, :string
    add_column :users, :password_digest, :string
    add_column :users, :disabled, :boolean, null: false, default: false
    add_column :users, :session_version, :integer, null: false, default: 0
    add_column :users, :last_login_at, :datetime
    add_index :users, :username, unique: true, where: "auth_provider = 'local'", name: "unique_local_username"
  end
end
