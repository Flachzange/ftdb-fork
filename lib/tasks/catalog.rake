namespace :catalog do
  def catalog_run(name, confirm: false)
    abort "Set FTDB_CONFIRM=#{name} to continue" if confirm && ENV["FTDB_CONFIRM"] != name
    CatalogSource.check!
    media = ENV.fetch("FTDB_MEDIA", "links")
    abort "Invalid FTDB_MEDIA" unless %w[links local missing].include?(media)
    CatalogProgress.run(name) { yield media }
  end

  desc "Initial public catalog load into an empty or untouched demo database"
  task import: :environment do
    abort "Set FTDB_CONFIRM=initial to import" unless ENV["FTDB_CONFIRM"] == "initial"
    catalog_run("initial") do |media|
      CatalogImport.new.import!
      CatalogMedia.new.run! unless media == "links"
    end
  end

  desc "Resume remaining parts lists and attachment links"
  task details: :environment do
    catalog_run("details", confirm: true) do |media|
      CatalogImport.new.details!
      CatalogMedia.new.run! unless media == "links"
    end
  end

  desc "First import of public catalog, parts lists and attachment links"
  task full: :environment do
    catalog_run("full", confirm: true) do |media|
      importer = CatalogImport.new
      importer.import!
      importer.details!
      CatalogMedia.new.run! unless media == "links"
    end
  end

  desc "Download missing catalog media from existing source links"
  task media: :environment do
    catalog_run("media", confirm: true) { CatalogMedia.new.run! }
  end

  desc "Preview remote changes without modifying the database"
  task diff: :environment do
    catalog_run("diff") { CatalogSync.new.compare!(deep: ENV["FTDB_DEEP"] == "1") }
  end

  desc "Apply conflict-free changes, retaining locally edited and missing records"
  task sync: :environment do
    catalog_run("sync", confirm: true) do |media|
      CatalogSync.new.compare!(apply: true, deep: ENV["FTDB_DEEP"] == "1")
      CatalogMedia.new.run! unless media == "links"
    end
  end

  desc "Read-only comparison of all public lists, links and local media presence"
  task verify: :environment do
    catalog_run("verify") do
      plan = CatalogSync.new.compare!(deep: true)
      missing = CatalogMedia.status
      raise "Catalog or media differences found" if missing.positive? ||
        plan.values.any? { |actions| actions.values.any? { |action| action != :same } }
    end
  end

  desc "Show local import progress without network access"
  task status: :environment do
    puts "Catalog source: #{CatalogSource.where(id: 1).pick(:origin) || 'unbound'}"
    puts CatalogProgress::STATUS.read if CatalogProgress::STATUS.file?
    CatalogMedia.status
    total = CatalogImportItem.count
    puts "Catalog: #{total - CatalogImportItem.where(completed_at: nil).count}/#{total} complete"
    baselines = ActiveSnapshot::Snapshot.where(item_type: "Part", item_id: CatalogImportItem.select(:id),
                                               identifier: CatalogImportItem::BASELINE).count
    puts "Initial snapshots: #{baselines}/#{total}"
    puts "Archived source revisions: #{CatalogRevision.count}"
    puts "Part list entries: #{PartListEntry.count}, attachments: #{Attachment.count}"
    puts "Missing upstream: #{CatalogSyncState.where.not(missing_since: nil).count}"
  end

  desc "Add attachment links for one local part by upstream ID"
  task attachments: :environment do
    id = Integer(ENV.fetch("PART_ID"), 10)
    abort "Invalid PART_ID" unless id.positive?
    catalog_run("attachments") { CatalogImport.new.attachments!(id) }
  end
end

namespace :catalog do
  desc "Archive public historical articles and parts lists by source index"
  task history: :environment do
    catalog_run("history", confirm: true) do
      entries = if ENV.key?("PART_ID") || ENV.key?("HIST_IDX")
        [{ "part_id" => Integer(ENV.fetch("PART_ID"), 10), "idx" => Integer(ENV.fetch("HIST_IDX"), 10) }]
      else
        JSON.parse(Rails.root.join("storage/catalog-history.json").read)
      end
      CatalogHistory.new.run!(entries)
    end
  end
end
