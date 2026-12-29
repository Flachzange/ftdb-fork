namespace :catalog do
  desc "Initial public catalog load into an empty or untouched demo database"
  task import: :environment do
    abort "Set FTDB_CONFIRM=initial to import" unless ENV["FTDB_CONFIRM"] == "initial"
    CatalogImport.new.import!
  end

  desc "Add attachment links for one local part by upstream ID"
  task attachments: :environment do
    id = Integer(ENV.fetch("PART_ID"), 10)
    abort "Invalid PART_ID" unless id.positive?
    CatalogImport.new.attachments!(id)
  end
end
