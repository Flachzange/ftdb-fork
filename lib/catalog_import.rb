require "net/http"
require "json"
require "set"
require "bigdecimal/util"

# Initial catalog only. Never synchronize over user edits or inventory.
class CatalogImport
  ORIGIN = "https://ft-datenbank.de"
  TABLES = [Category, PartGroup, Part, PartHistNumber, ProdPeriod, Attachment, PartListEntry, MyPart].freeze

  def import!
    check_target!
    categories = fetch("/categories.json")
    result = fetch("/parts.json")
    parts = result.fetch("content")
    raise "Incomplete catalog" unless parts.is_a?(Array) && parts.any? && parts.size == result.fetch("totalElements")
    raise "Missing categories" unless categories.is_a?(Array) && categories.any?

    rows = prepare(categories, parts)
    transaction do
      if check_target! == :demo
        [PartHistNumber, Part, PartGroup, Category].each(&:delete_all)
      end
      insert_categories(rows.fetch(Category))
      [PartGroup, Part, PartHistNumber, ProdPeriod].each do |model|
        rows.fetch(model).each_slice(500) { |batch| model.insert_all!(batch) }
      end
      rows.fetch(Attachment).each_slice(500) { |batch| Attachment.insert_all!(batch) }
      Part.connection.execute(<<~SQL)
        UPDATE parts SET image_id = attachments.id FROM attachments
        WHERE attachments.part_id = parts.id
      SQL
      rows.each do |model, records|
        raise "Count mismatch: #{model}" unless model.count == records.size
      end
      [Category, PartGroup, Part].each { |m| m.connection.reset_pk_sequence!(m.table_name) }
    end
    puts rows.map { |m, records| "#{m}: #{records.size}" }.join(", ")
  end

  # Explicit single-article opt-in. Never download binaries or remove existing links.
  def attachments!(id)
    part = Part.find(id)
    remote = fetch("/parts/#{id}.json")
    check_identity!(part, remote)
    links = fetch("/parts/#{id}/attachments.json")
    raise "Invalid attachments" unless links.is_a?(Array)
    part.with_lock do
      check_identity!(part, remote)
      links.each do |row|
        url = absolute_link(row.fetch("path"))
        attachment = part.attachments.find_or_initialize_by(link: url)
        next unless attachment.new_record? || (attachment.id == part.image_id && attachment.title == "Hauptbild")
        attachment.update!(title: row.fetch("title"), ftdb30TicketNumber: row["ftdb30TicketNumber"])
      end
    end
    puts "Part #{id}: #{part.attachments.count} attachments"
  end

  private

  def check_identity!(part, remote)
    return if remote.fetch("id") == part.id && remote.fetch("part_group").fetch("id") == part.part_group_id &&
              remote.fetch("current_number") == part.current_number && remote["sfpartsid"] == part.sfpartsid

    raise "Local part does not match remote part"
  end

  def fetch(path)
    uri = URI(ORIGIN + path)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 10, read_timeout: 120) do |http|
      http.max_retries = 0
      http.get(uri.request_uri, "Accept" => "application/json")
    end
    response.value
    JSON.parse(response.body)
  end

  def absolute_link(path)
    raise "Missing link" unless path.is_a?(String) && path.present?
    url = path.start_with?("/") && !path.start_with?("//") ? ORIGIN + path : path
    uri = URI.parse(url)
    raise "Unsupported link" unless uri.is_a?(URI::HTTP) && uri.host.present? && !uri.userinfo
    url
  end

  def transaction
    Part.transaction do
      names = TABLES.map(&:quoted_table_name).join(", ")
      Part.connection.execute("LOCK TABLE #{names} IN SHARE ROW EXCLUSIVE MODE")
      yield
    end
  end

  def check_target!
    raise "PostgreSQL required" unless Part.connection.adapter_name == "PostgreSQL"
    return :empty if TABLES.none?(&:exists?)
    if TABLES.map(&:count) == [1, 1, 1, 1, 0, 0, 0, 0]
      part = Part.first
      group = part.part_group
      category = group.category
      history = PartHistNumber.first
      demo = part.current_number == "DEMO-1" && part.year == 2020 && history.part_id == part.id &&
             history.number == "DEMO-1" && history.year == 2020 && group.title == "Demoartikel (lokal)" &&
             category.title == "Lokale Testdaten" && !category.parent_id && !category.sfpartsid &&
             [category, group, part].all? { |record| record.remarks.nil? } &&
             part.attributes.except("id", "part_group_id", "year", "current_number", "created_at", "updated_at", "bio", "price_currency").values.compact.empty? &&
             !part.bio && group.attributes.except("id", "category_id", "title", "created_at", "updated_at").values.compact.empty?
      return :demo if demo
    end
    raise "Target contains local data. Initial import refused."
  end

  def insert_categories(records)
    pending = records
    inserted = Set.new
    until pending.empty?
      batch, pending = pending.partition { |c| c[:parent_id].nil? || inserted.include?(c[:parent_id]) }
      raise "Category cycle or unknown parent" if batch.empty?
      Category.insert_all!(batch)
      inserted.merge(batch.pluck(:id))
    end
  end

  def enum_index(value, values)
    return if value.nil?
    values.index(value.to_sym) || raise("Unknown catalog value: #{value}")
  end

  def prepare(categories, parts)
    rows = { Category => [], PartGroup => [], Part => [], PartHistNumber => [], ProdPeriod => [], Attachment => [] }
    categories.each do |c|
      rows[Category] << { id: c.fetch("id"), title: c.fetch("title"), parent_id: c.fetch("parent_id"),
                          remarks: c["remarks"], sfpartsid: c["sfpartsid"] }
    end
    groups = {}
    parts.each do |p|
      id = p.fetch("id")
      g = p.fetch("part_group")
      gid = g.fetch("id")
      group = { id: gid, title: g.fetch("title"), category_id: g.fetch("category").fetch("id"),
                weight: g["weight"], width: g["width"], height: g["height"], length: g["length"], remarks: g["remarks"] }
      raise "Conflicting group #{gid}" if groups.key?(gid) && groups[gid] != group
      groups[gid] = group
      price = p.fetch("price")
      value = price.fetch("foreign_price")
      currency = price.fetch("foreign_currency")
      rows[Part] << {
        id: id, part_group_id: gid, year: p.fetch("year"), current_number: p.fetch("current_number"),
        color1: enum_index(p["color1"], Part::COLORS), color2: enum_index(p["color2"], Part::COLORS),
        color3: enum_index(p["color3"], Part::COLORS), language: enum_index(p["language"], Part::LANGUAGES),
        bio: p["bio"], sfpartsid: p["sfpartsid"], ftdb30TicketNumber: p["ftdb30TicketNumber"],
        remarks: p["remarks"], model_count: p["model_count"], base_price: price["base_price"],
        price_currency: currency, price_cents: value.nil? ? nil : Money.from_amount(value.to_d, currency).fractional
      }
      p.fetch("hist_numbers").each do |h|
        rows[PartHistNumber] << { part_id: id, year: h.fetch("year"), number: h.fetch("number") }
      end
      p.fetch("prod_periods").each do |period|
        rows[ProdPeriod] << { part_id: id, from: period.fetch("from"), until: period.fetch("until") }
      end
      if p["image"].present?
        rows[Attachment] << { part_id: id, title: "Hauptbild", link: absolute_link(p["image"]) }
      end
    end
    rows[PartGroup] = groups.values
    rows
  end
end
