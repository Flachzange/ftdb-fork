namespace :catalog do
  def catalog_media_mode
    mode = ENV.fetch("FTDB_MEDIA", "links")
    abort "Invalid FTDB_MEDIA" unless %w[links local missing].include?(mode)
    mode
  end

  desc "Initial public catalog load into an empty or untouched demo database"
  task import: :environment do
    abort "Set FTDB_CONFIRM=initial to import" unless ENV["FTDB_CONFIRM"] == "initial"
    mode = catalog_media_mode
    CatalogImport.new.import!
    CatalogMedia.new.run! unless mode == "links"
  end

  desc "Resume remaining parts lists and attachment links"
  task details: :environment do
    abort "Set FTDB_CONFIRM=details to continue" unless ENV["FTDB_CONFIRM"] == "details"
    $stdout.sync = true
    mode = catalog_media_mode
    CatalogImport.new.details!
    CatalogMedia.new.run! unless mode == "links"
  end

  desc "First import of public catalog, parts lists and attachment links"
  task full: :environment do
    abort "Set FTDB_CONFIRM=full to import" unless ENV["FTDB_CONFIRM"] == "full"
    $stdout.sync = true
    mode = catalog_media_mode
    importer = CatalogImport.new
    importer.import!
    importer.details!
    CatalogMedia.new.run! unless mode == "links"
  end

  desc "Download missing catalog media from existing source links"
  task media: :environment do
    abort "Set FTDB_CONFIRM=media to continue" unless ENV["FTDB_CONFIRM"] == "media"
    $stdout.sync = true
    CatalogMedia.new.run!
  end

  desc "Show local import progress without network access"
  task status: :environment do
    CatalogMedia.status
    total = CatalogImportItem.count
    puts "Catalog: #{total - CatalogImportItem.where(completed_at: nil).count}/#{total} complete"
    baselines = ActiveSnapshot::Snapshot.where(item_type: "Part", item_id: CatalogImportItem.select(:id),
                                               identifier: CatalogImportItem::BASELINE).count
    puts "Initial snapshots: #{baselines}/#{total}"
    puts "Part list entries: #{PartListEntry.count}, attachments: #{Attachment.count}"
  end

  desc "Add attachment links for one local part by upstream ID"
  task attachments: :environment do
    id = Integer(ENV.fetch("PART_ID"), 10)
    abort "Invalid PART_ID" unless id.positive?
    CatalogImport.new.attachments!(id)
  end
end
