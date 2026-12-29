# Synthetic GitHub Actions fixture. No HTTP. Only run in an ephemeral CI database.
raise "CI only" unless ENV["FTDB_CATALOG_CI"] == "1"
class FixtureCatalog < CatalogImport
  attr_reader :requests, :data

  def initialize
    @requests = []
    part = {
      id: 19160, year: 2020, current_number: "TEST-1", color1: "red", language: "de",
      part_group: { id: 22, title: "Test", category: { id: 3 } },
      price: { foreign_price: 1.23, foreign_currency: "EUR", base_price: 1.23 },
      hist_numbers: [{ year: 2020, number: "TEST-1" }],
      prod_periods: [{ from: 2020, until: 2022 }], image: "/demo.jpg"
    }
    @data = JSON.parse(JSON.generate({
      "/categories.json" => [{ id: 3, title: "Child", parent_id: 2 }, { id: 2, title: "Root", parent_id: nil }],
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
part = Part.find(19160)
raise unless part.part_group.category.parent.title == "Root" && part.part_group.variants.size == 2
raise unless part.price_cents == 123 && part.color1 == :red && part.language == :de
raise unless part.prod_periods.first.until == 2022 && part.hist_numbers.first.number == "TEST-1"
raise unless part.image.url == "https://ft-datenbank.de/demo.jpg"
expect_failure("local data") { test.import! }
remote = test.data.fetch("/parts/19160.json")
remote["sfpartsid"] = "wrong-id"
expect_failure("does not match") { test.attachments!(part.id) }
raise if test.requests.include?("/parts/19160/attachments.json")
remote.delete("sfpartsid")
2.times { test.attachments!(part.id) }
raise unless part.reload.image.title == "Foto" && part.attachments.count == 2
raise unless part.attachments.find_by!(title: "PDF").url == "https://ft-datenbank.de/guide.pdf"
raise unless Part.connection.select_value("SELECT nextval(pg_get_serial_sequence('parts','id'))") > 19161
puts "Catalog checks OK"
