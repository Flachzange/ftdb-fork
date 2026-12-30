# Synthetic GitHub Actions fixture. No HTTP. Only run in an ephemeral CI database.
raise "CI only" unless ENV["FTDB_CATALOG_CI"] == "1"
class FixtureCatalog < CatalogImport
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
    @data = JSON.parse(JSON.generate({
      "/categories.json" => [{ id: 3, title: "Child", parent_id: 2, updated_at: "2020-01-01T00:00:00Z" }, { id: 2, title: "Root", parent_id: nil }],
      "/parts.json" => { content: [part, part.merge(id: 19161, color1: "blue", image: nil)], totalElements: 2 },
      "/parts/19160.json" => part,
      "/parts/19160/attachments.json" => [{ title: "Foto", path: "/demo.jpg" }, { title: "PDF", path: "/guide.pdf" }]
    }))
  end

  def fetch(path)
    @requests << path
    data.fetch(path)
  end
end

def expect_failure(message)
  yield
  raise "Unexpected success"
rescue RuntimeError => e
  raise unless e.message.include?(message)
end

ENV.delete("FTDB_SOURCE_URL")
expect_failure("FTDB_SOURCE_URL fehlt") { FixtureCatalog.new.import! }
%w[ftp://example.org https://example.org/path http://user:pw@example.org https://example.org?q=1 http://example.org:70000].each do |bad|
  ENV["FTDB_SOURCE_URL"] = bad
  expect_failure("FTDB_SOURCE_URL") { CatalogSource.check! }
end
ENV["FTDB_SOURCE_URL"] = "https://SOURCE.invalid:443/"
raise unless CatalogSource.url == "https://source.invalid"
ENV["FTDB_SOURCE_URL"] = "http://127.0.0.1:3000/"
raise unless CatalogSource.url == "http://127.0.0.1:3000"
raise if CatalogSource.matches?(URI("http://127.0.0.1:3001/x")) || CatalogSource.matches?(URI("https://127.0.0.1:3000/x"))
test = FixtureCatalog.new
test.data["/parts.json"]["totalElements"] = 3
expect_failure("Incomplete") { test.import! }
test.data["/parts.json"]["totalElements"] = 2
test.data["/categories.json"].first["parent_id"] = 44
expect_failure("unknown parent") { test.import! }
raise unless Part.count == 1 && Part.first.current_number == "DEMO-1"
test = FixtureCatalog.new
test.import!
raise unless test.requests == %w[/categories.json /parts.json]
raise unless CatalogSource.find(1).origin == "http://127.0.0.1:3000"
ENV["FTDB_SOURCE_URL"] = "https://other.invalid"
expect_failure("weicht") { test.details! }
expect_failure("weicht") { test.attachments!(19160) }
expect_failure("weicht") { CatalogMedia.new.run! }
expect_failure("weicht") { CatalogSync.new.compare! }
expect_failure("weicht") { CatalogHistory.new.run!([]) }
ENV["FTDB_SOURCE_URL"] = "http://127.0.0.1:3000"
puts "Mandatory source, normalization, media scope and source switch protection OK"
part = Part.find(19160)
raise unless part.part_group.category.parent.title == "Root" && part.part_group.variants.size == 2
raise unless part.price_cents == 123 && part.color1 == :red && part.language == :de
raise unless part.prod_periods.first.until == 2022 && part.hist_numbers.first.number == "TEST-1"
raise unless part.image.url == "#{CatalogSource.url}/demo.jpg"
expect_failure("local data") { test.import! }
remote = test.data.fetch("/parts/19160.json")
remote["sfpartsid"] = "wrong-id"
expect_failure("does not match") { test.attachments!(part.id) }
raise if test.requests.include?("/parts/19160/attachments.json")
remote.delete("sfpartsid")
2.times { test.attachments!(part.id) }
raise unless part.reload.image.title == "Foto" && part.attachments.count == 2
raise unless part.attachments.find_by!(title: "PDF").url == "#{CatalogSource.url}/guide.pdf"
raise unless Part.connection.select_value("SELECT nextval(pg_get_serial_sequence('parts','id'))") > 19161
puts "Catalog checks OK"

# A failed second item must roll back its own links, but keep the first one.
components = test.data.fetch("/parts.json").fetch("content")
test.data["/parts/19160/partlist.json"] = [components.last.merge("amount" => 4, "part_number" => "OLD-7")]
test.data["/parts/19161/partlist.json"] = [components.first.merge("amount" => 0, "part_number" => nil)]
test.data["/parts/19161/attachments.json"] = [{ "path" => "/poster.pdf", "title" => "Poster" }]
expect_failure("Invalid amount") { test.details! }
raise unless CatalogImportItem.where(completed_at: nil).pluck(:id) == [19161]
raise if Attachment.exists?(part_id: 19161)
raise if Part.find(19161).snapshots.exists?
baseline = part.snapshots.find_by!(identifier: CatalogImportItem::BASELINE)
raise unless baseline.metadata["origin"] == "local_initial_import"
raise unless baseline.metadata.dig("source_info", "changedate") == "2020-05-01T10:00:00.123Z"
raise unless baseline.metadata.dig("source_info", "category", "updated_at") == "2020-01-01T00:00:00Z"
raise unless baseline.created_at.year > 2020
groups = baseline.snapshot_items.group_by(&:child_group_name)
raise unless groups.fetch("part_list").sole.object.fetch("item_id") == 19161
raise unless groups.fetch("attachments").size == 2
raise unless groups.fetch("hist_numbers").sole.object.fetch("number") == "TEST-1"
raise unless groups.fetch("prod_periods").sole.object.fetch("from") == 2020
raise unless groups.fetch("part_group").sole.item_id == 22
raise unless PartListEntry.pluck(:part_id, :item_id, :amount, :part_number) == [[19160, 19161, 4, "OLD-7"]]

test.data["/parts/19161/partlist.json"] = []
test.requests.clear
test.details!
raise unless test.requests == %w[/parts/19161/partlist.json /parts/19161/attachments.json]
raise unless Attachment.where(part_id: 19161).count == 1
test.requests.clear
test.details!
raise unless test.requests.empty? && CatalogImportItem.where(completed_at: nil).empty?

local_snapshot = part.reload.create_snapshot!
# An existing different quantity must never be silently replaced.
CatalogImportItem.find(19160).update!(completed_at: nil)
test.data["/parts/19160/partlist.json"].first["amount"] = 5
expect_failure("Existing parts list differs") { test.details! }
raise unless PartListEntry.first.amount == 4
test.data["/parts/19160/partlist.json"].first["amount"] = 4
test.details!
raise unless PartListEntry.count == 1 && Attachment.count == 3
raise unless part.snapshots.order(:id).pluck(:id) == [baseline.id, local_snapshot.id]
raise unless Part.find(19161).snapshots.count == 1
puts "Baseline, source timestamps, rollback and local history checks OK"

class RetryFixture < CatalogImport
  attr_reader :delays

  def initialize
    @delays = []
  end

  def sleep(seconds)
    @delays << seconds
  end

  def request_json(path)
    return [] if @second
    @second = true
    response = Net::HTTPTooManyRequests.new("1.1", "429", "Too Many Requests")
    response["Retry-After"] = "12"
    response.value
  end
end

original_delay = ENV["FTDB_REQUEST_DELAY_MS"]
begin
  { nil => [12, 0.25], "0" => [12], "125" => [12, 0.125], "1000" => [12, 1.0] }.each do |value, expected|
    ENV["FTDB_REQUEST_DELAY_MS"] = value
    retry_test = RetryFixture.new
    raise unless retry_test.send(:fetch, "/test") == [] && retry_test.delays == expected
    retry_test.send(:fetch, "/next")
    raise unless retry_test.delays == expected + expected.drop(1)
  end
  ["", "-1", "2.5", "abc"].each do |bad|
    ENV["FTDB_REQUEST_DELAY_MS"] = bad
    expect_failure("FTDB_REQUEST_DELAY_MS") { RetryFixture.new.send(:fetch, "/invalid") }
  end
ensure
  ENV["FTDB_REQUEST_DELAY_MS"] = original_delay
end
puts "Request delay default, overrides, validation and Retry-After OK"
puts "Details, conflict protection, retry and resume OK"

# No public requests: use in-memory HTTP responses and real disk storage.
class MediaFixture < CatalogDownload
  attr_reader :paths, :headers, :delays
  PNG = Base64.strict_decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=")
  PDF = "%PDF-1.4\n% synthetic document\n%%EOF\n".b

  def initialize
    super
    @paths = []
    @headers = []
    @delays = []
  end

  def sleep(seconds)
    @delays << seconds
  end

  def request(uri, headers)
    @paths << uri.path
    @headers << headers
    if uri.path == "/demo.jpg" || uri.path == "/external"
      response = Net::HTTPFound.new("1.1", "302", "Found")
      response["Location"] = uri.path == "/external" ? "https://example.org/no" : "/disk/demo.png"
      yield response
      return
    end
    data = case uri.path
           when "/disk/demo.png" then PNG
           when "/guide.pdf", "/poster.pdf" then PDF
           when "/bad.pdf" then "<html>error</html>"
           else raise "Unexpected request"
           end
    if headers["Range"]
      raise unless headers["Range"] == "bytes=8-" && headers["If-Range"] == '"fixture"'
      response = Net::HTTPPartialContent.new("1.1", "206", "Partial Content")
      response["Content-Range"] = "bytes 8-#{data.bytesize - 1}/#{data.bytesize}"
      data = data.byteslice(8..)
    else
      response = Net::HTTPOK.new("1.1", "200", "OK")
    end
    response["Content-Length"] = data.bytesize.to_s
    response["ETag"] = '"fixture"'
    if uri.path == "/guide.pdf" && !@interrupted
      @interrupted = true
      data = data.byteslice(0, 8)
    end
    response.define_singleton_method(:read_body) { |&block| block.call(data) }
    yield response
  end
end

downloader = MediaFixture.new
media = CatalogMedia.new(download: downloader)
origin = CatalogSource.url
copy = Attachment.create!(part: Part.find(19161), link: "#{origin}/demo.jpg", title: "Copy")
media.run!
raise unless downloader.paths.count("/demo.jpg") == 1 && downloader.paths.count("/guide.pdf") == 2
raise unless downloader.delays == [5] # Only the failed request should introduce a pause.
raise unless part.reload.image.file.download == MediaFixture::PNG
raise unless part.image.file.content_type == "image/png" && part.image.url.start_with?("/rails/active_storage/")
raise unless copy.reload.file.blob == part.image.file.blob
guide = Attachment.find_by!(link: "#{origin}/guide.pdf")
raise unless guide.file.download == MediaFixture::PDF && guide.file.content_type == "application/pdf"
raise unless guide.file.blob == Attachment.find_by!(title: "Poster").file.blob
downloader.paths.clear
CatalogMedia.new(download: downloader).run!
raise unless downloader.paths.empty?
guide.file.blob.service.delete(guide.file.blob.key)
media.run!
raise unless guide.reload.file.download == MediaFixture::PDF && downloader.paths.size == 1
bad = Attachment.create!(part: part, link: "#{origin}/bad.pdf", title: "Invalid")
external = Attachment.create!(part: part, link: "#{origin}/external", title: "External")
expect_failure("2 media files unavailable") { media.run! }
raise if external.reload.file.attached? || bad.reload.file.attached?
raise unless bad.url == "#{origin}/bad.pdf"
bad.destroy!
external.destroy!
require "vips"
raise unless Vips::Image.new_from_buffer(part.image.file.download, "").width == 1
expect_failure("Storage reserve reached") { downloader.send(:reserve!, 2**62) }
raise unless downloader.headers.any? { |h| h["Range"] == "bytes=8-" }
puts "Media transfer, local storage, resume, deduplication and recovery OK"
