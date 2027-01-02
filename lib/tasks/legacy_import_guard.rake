# The original import tasks delete inventories, articles or attachments without
# asking. With articles in the database they only run after a confirmation.
namespace :db do
  %w[importftdb updateftdb].each do |name|
    guard = "confirm_#{name}"
    task guard => :environment do
      next if Part.none? && MyPart.none?
      next if ENV["FTDB_CONFIRM"] == name
      abort "db:#{name} deletes existing data. Use the catalog:* tasks instead, or set FTDB_CONFIRM=#{name} to continue."
    end
    task name => guard
  end
end
