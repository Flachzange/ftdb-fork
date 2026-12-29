namespace :catalog do
  desc "Initial public catalog load into an empty or untouched demo database"
  task import: :environment do
    abort "Set FTDB_CONFIRM=initial to import" unless ENV["FTDB_CONFIRM"] == "initial"
    CatalogImport.new.import!
  end

  desc "Resume remaining parts lists and attachment links"
  task details: :environment do
    abort "Set FTDB_CONFIRM=details to continue" unless ENV["FTDB_CONFIRM"] == "details"
    $stdout.sync = true
    CatalogImport.new.details!
  end

  desc "First import of public catalog, parts lists and attachment links"
  task full: :environment do
    abort "Set FTDB_CONFIRM=full to import" unless ENV["FTDB_CONFIRM"] == "full"
    $stdout.sync = true
    importer = CatalogImport.new
    importer.import!
    importer.details!
  end

  desc "Show local import progress without network access"
  task status: :environment do
    total = CatalogImportItem.count
    puts "Catalog: #{total - CatalogImportItem.where(completed_at: nil).count}/#{total} complete"
    puts "Part list entries: #{PartListEntry.count}, attachments: #{Attachment.count}"
  end

  desc "Add attachment links for one local part by upstream ID"
  task attachments: :environment do
    id = Integer(ENV.fetch("PART_ID"), 10)
    abort "Invalid PART_ID" unless id.positive?
    CatalogImport.new.attachments!(id)
  end
end
