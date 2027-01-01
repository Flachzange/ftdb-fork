# Runs after the synthetic initial import. Everything here rolls back.
raise "CI only" unless ENV["FTDB_CATALOG_CI"] == "1"
ENV["FTDB_SOURCE_URL"] = "http://127.0.0.1:3000"
class SyncFixture < CatalogSync
  attr_reader :requests, :data

  def initialize
    @requests = []
    part = {
      id: 19160, changedate: "2020-05-01T10:00:00.123Z", year: 2020, current_number: "TEST-1", color1: "red", language: "de",
      part_group: { id: 22, title: "Test", category: { id: 3 } },
      price: { foreign_price: 1.23, foreign_currency: "EUR", base_price: 1.23 },
      hist_numbers: [{ year: 2020, number: "TEST-1" }],
      prod_periods: [{ from: 2020, until: 2022 }], image: "/demo.jpg"
    }
    second = part.merge(id: 19161, color1: "blue", image: nil)
    @data = JSON.parse(JSON.generate({
      "/categories.json" => [{ id: 3, title: "Child", parent_id: 2 }, { id: 2, title: "Root", parent_id: nil }],
      "/parts.json" => { content: [part, second], totalElements: 2 },
      "/parts/19160/partlist.json" => [second.merge(amount: 4, part_number: "OLD-7")],
      "/parts/19161/partlist.json" => [],
      "/parts/19160/attachments.json" => [{ title: "Foto", path: "/demo.jpg" }, { title: "PDF", path: "/guide.pdf" }],
      "/parts/19161/attachments.json" => [{ title: "Poster", path: "/poster.pdf" }]
    }))
  end

  def fetch(path)
    @requests << path
    data.fetch(path)
  end
end

Part.transaction do
  # The media test added an extra local attachment.
  Attachment.where(title: "Copy").delete_all
  sync = SyncFixture.new
  plan = sync.compare!
  raise "Unexpected baseline #{plan}" unless plan.values.all? { |actions| actions.values.uniq == [:same] }
  raise unless sync.requests.size == 2
  raise unless sync.compare!(deep: true)[Part].values.uniq == [:same]
  # Simulate updating the app halfway through a pre-delta initial import.
  CatalogSyncState.where.not(kind: "Part").delete_all
  CatalogSyncState.where(kind: "Part", source_id: 19160).delete_all
  raise unless sync.compare!(apply: true)[Part].values.uniq == [:same]
  raise unless CatalogSyncState.where(kind: "Part").count == 2
  puts "Partial legacy baseline recovery OK"
  data = sync.data
  parts = data.fetch("/parts.json").fetch("content")
  data["/parts/19160/partlist.json"].first["amount"] = 6
  raise unless sync.compare!(deep: true)[Part][19160] == :update
  parts.first["changedate"] = "2021-01-01T00:00:00Z"
  parts.first["remarks"] = "online"
  parts.first["image"] = "/new.jpg"
  data["/parts/19160/attachments.json"] << { "title" => "New", "path" => "/new.jpg" }
  third = parts.last.deep_dup.merge("id" => 30000, "current_number" => "NEW", "color1" => "white")
  parts << third
  data["/parts.json"]["totalElements"] += 1
  data["/parts/30000/partlist.json"] = []
  data["/parts/30000/attachments.json"] = []
  data["/parts/19160/partlist.json"] << third.merge("amount" => 2, "part_number" => "NEW")
  plan = sync.compare!
  raise unless plan[Part] == { 19160 => :update, 19161 => :same, 30000 => :new }
  raise if Part.exists?(30000) || Part.find(19160).remarks
  PartSupplement.create!(part_id: 19160, item_id: 19161, online_only: true)
  CatalogProgress.run("sync-test") { sync.compare!(apply: true) }
  raise "Lost kit document" unless PartSupplement.sole.online_only
  raise unless JSON.parse(CatalogProgress::STATUS.read).values_at("state", "percent") == ["finished", 100.0]
  raise unless Part.find(19160).image.link.end_with?("/new.jpg")
  raise unless Part.find(19160).remarks == "online"
  raise unless PartListEntry.order(:item_id).pluck(:amount) == [6, 2]
  raise unless Part.find(30000).snapshots.count == 1
  sync.requests.clear
  raise unless sync.compare!(apply: true)[Part].values.uniq == [:same] && sync.requests.size == 2
  Part.where(id: 19161).update_all(remarks: "local")
  raise unless sync.compare![Part][19161] == :local
  parts[1]["remarks"] = "remote"
  raise unless sync.compare!(apply: true)[Part][19161] == :conflict && Part.find(19161).remarks == "local"
  parts.pop
  data["/parts.json"]["totalElements"] -= 1
  sync.compare!(apply: true)
  raise unless Part.exists?(30000) && CatalogSyncState.find_by!(kind: "Part", source_id: 30000).missing_since
  puts "Delta preview, deep comparison, new IDs, snapshots, conflict, retention and progress OK"
  raise ActiveRecord::Rollback
end

# Use actual Rails routes and templates in the synthetic local container only.
class HistoryFixture < CatalogHistory
  attr_reader :paths
  def initialize
    @paths = []
  end
  def fetch(path)
    @paths << path
    raise unless CatalogSource.url == "http://127.0.0.1:3000"
    request_json(path)
  end
end

original_ids = Part.find(19160).snapshots.pluck(:id)
history = HistoryFixture.new
entry = { "part_id" => 19160, "idx" => 0 }
history.run!([entry])
raise unless history.paths.size == 2
revision = CatalogRevision.find_by!(part_id: 19160, source_index: 0)
raise unless revision.article["id"] == 19160 && revision.components.first.values_at("amount", "part_number") == [4, "OLD-7"]
history.run!([entry.merge("created_at" => "2020-05-01T10:00:00Z")])
raise unless history.paths.size == 2 && revision.reload.effective_at.year == 2020
raise unless CatalogRevision.count == 1 && Part.find(19160).snapshots.pluck(:id) == original_ids
raise unless Net::HTTP.get(URI("http://127.0.0.1:3000/parts/19160")).include?("Importierte Historie")
puts "Catalog history JSON, parts list, local display and resume OK"
