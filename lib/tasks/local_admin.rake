require "io/console"

namespace :local_auth do
  desc "Create the first active local administrator interactively"
  task bootstrap: :environment do
    I18n.locale = ENV.fetch("FTDB_LOCALE", "de") == "en" ? :en : :de
    label = ->(key) { I18n.t(key, scope: :local_auth) }
    abort label.call(:cli_mode) unless FtdbAuth.local?
    abort label.call(:cli_tty) unless STDIN.tty?
    abort label.call(:cli_exists) if User.active_admins.exists?
    print "#{label.call(:username)}: "
    name = STDIN.gets.to_s.strip
    print "#{label.call(:email)}: "
    email = STDIN.gets.to_s.strip
    password = STDIN.getpass("#{label.call(:password_rules)} #{label.call(:password)}: ")
    confirmation = STDIN.getpass("#{label.call(:repeat)}: ")
    abort label.call(:mismatch) unless password.present? && password == confirmation
    User.transaction do
      User.connection.execute("LOCK TABLE users IN SHARE ROW EXCLUSIVE MODE") if User.connection.adapter_name == "PostgreSQL"
      abort label.call(:cli_exists) if User.active_admins.exists?
      user = User.local_accounts.new(username: name, email: email, group: :admin,
                                     password: password, password_confirmation: confirmation)
      abort user.local_validation_messages.join(", ") unless user.save
    end
    puts label.call(:cli_done)
  end
end
