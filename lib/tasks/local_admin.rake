require "io/console"

namespace :local_auth do
  desc "Create the first active local administrator interactively"
  task bootstrap: :environment do
    abort "Set FTDB_AUTH_MODE=local first" unless FtdbAuth.local?
    abort "Interactive terminal required" unless STDIN.tty?
    abort "Active administrator already exists" if User.active_admins.exists?
    print "Benutzername: "
    name = STDIN.gets.to_s.strip
    print "E-Mail: "
    email = STDIN.gets.to_s.strip
    password = STDIN.getpass("Passwort (mind. 15 Zeichen, max. 72 Bytes): ")
    confirmation = STDIN.getpass("Wiederholen: ")
    abort "Passwörter stimmen nicht überein" unless password.present? && password == confirmation
    User.transaction do
      User.connection.execute("LOCK TABLE users IN SHARE ROW EXCLUSIVE MODE") if User.connection.adapter_name == "PostgreSQL"
      abort "Active administrator already exists" if User.active_admins.exists?
      user = User.local_accounts.new(username: name, email: email, group: :admin,
                                     password: password, password_confirmation: confirmation)
      abort user.errors.full_messages.join(", ") unless user.save
    end
    puts "Administrator angelegt."
  end
end
