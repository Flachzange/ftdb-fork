require "net/http"
require "json"
require "set"
require "time"
require "bigdecimal/util"

# Initial catalog only. Never synchronize over user edits or inventory.
class CatalogImport
  include CatalogRequests
  TABLES = [Category, PartGroup, Part, PartHistNumber, ProdPeriod, Attachment, PartListEntry, MyPart].freeze

  def import!
    CatalogSource.check!
    check_target!
    CatalogProgress.current&.phase("catalog", 2)
    rows = download_index
    import_rows(rows)
  end

  private def download_index
    categories = fetch("/categories.json")
    CatalogProgress.current&.set(done: 1)
    result = fetch("/parts.json")
    parts = result.fetch("content")
    raise "Incomplete catalog" unless parts.is_a?(Array) && parts.any? && parts.size == result.fetch("totalElements")
    raise "Missing categories" unless categories.is_a?(Array) && categories.any?

    CatalogProgress.current&.set(done: 2)
    prepare(categories, parts)
  end

  private def import_rows(rows)
    transaction do
      if check_target! == :demo
        [PartHistNumber, Part, PartGroup, Category].each(&:delete_all)
      end
      CatalogSource.bind!
      insert_categories(rows.fetch(Category))
      CatalogSyncState.seed!(rows)
      [PartGroup, Part, PartHistNumber, ProdPeriod, CatalogImportItem].each do |model|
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
    CatalogSource.check!
    part = Part.find(id)
    remote = fetch("/parts/#{id}.json")
    check_identity!(part, remote)
    links = fetch("/parts/#{id}/attachments.json")
    raise "Invalid attachments" unless links.is_a?(Array)
    part.with_lock do
      CatalogSource.bind!
      check_identity!(part, remote)
      add_links(part, links)
    end
    puts "Part #{id}: #{part.attachments.count} attachments"
  end

  # One worker per database, even if a second container is started.
  def details!
    with_import_lock do
      total = CatalogImportItem.count
      raise "No catalog checkpoints. Run the initial import first." if total.zero?
      pending = CatalogImportItem.where(completed_at: nil)
      done = total - pending.count
      puts "Catalog: #{done}/#{total} complete"
      progress = CatalogProgress.current
      progress&.phase("details", total, done)
      progress&.set(entries: PartListEntry.count, attachments: Attachment.count)
      pending.find_each(batch_size: 100) do |item|
        progress&.set(current_id: item.id)
        import_details(item)
        done += 1
        progress&.set(done: done)
        puts "Catalog: #{done}/#{total} complete (part #{item.id})" if done % 25 == 0 || done == total
      rescue StandardError => e
        warn "Stopped at part #{item.id}: #{e.message}. Resume with catalog:details."
        raise
      end
    end
  end

  private

  def add_links(part, links)
    links.each do |row|
      url = absolute_link(row.fetch("path"))
      attachment = part.attachments.find_or_initialize_by(link: url)
      next unless attachment.new_record? || (attachment.id == part.image_id && attachment.title == "Hauptbild")
      CatalogProgress.current&.add(:attachments) if attachment.new_record?
      attachment.update!(title: row.fetch("title"), ftdb30TicketNumber: row["ftdb30TicketNumber"])
    end
  end

  def import_details(item)
    part = Part.find(item.id)
    verify_source!(part, item)
    entries = fetch("/parts/#{item.id}/partlist.json")
    links = fetch("/parts/#{item.id}/attachments.json")
    raise "Invalid detail response" unless entries.is_a?(Array) && links.is_a?(Array)

    # No HTTP requests inside the transaction. Protect local changes on retries.
    item.with_lock do
      return if item.completed_at
      part.lock!
      verify_source!(part, item)
      add_links(part, links)
      import_entries(part, entries)
      CatalogSyncState.complete!(part.id)
      item.record_baseline!(part.reload)
      item.update!(completed_at: Time.current)
    end
  end

  def verify_source!(part, item)
    unless part.part_group_id == item.part_group_id && part.current_number == item.current_number &&
           part.sfpartsid == item.sfpartsid
      raise "Part #{part.id} no longer matches the original catalog"
    end
  end

  def import_entries(part, entries)
    ids = entries.map { |row| row.fetch("id") }
    raise "Invalid or duplicate item IDs" unless ids.all? { |id| id.is_a?(Integer) && id.positive? } && ids.uniq == ids
    components = Part.where(id: ids).index_by(&:id)
    sources = CatalogImportItem.where(id: ids).index_by(&:id)
    rows = entries.map do |row|
      id = row.fetch("id")
      component = components.fetch(id)
      verify_source!(component, sources.fetch(id))
      check_identity!(component, row)
      amount = row.fetch("amount")
      raise "Invalid amount for #{id}" unless amount.is_a?(Integer) && amount.positive?
      { part_id: part.id, item_id: id, amount: amount, part_number: row.fetch("part_number") }
    end
    existing = PartListEntry.where(part_id: part.id).order(:item_id).pluck(:item_id, :amount, :part_number)
    expected = rows.map { |r| r.values_at(:item_id, :amount, :part_number) }.sort_by(&:first)
    return if existing == expected
    raise "Existing parts list differs for #{part.id}" if existing.any?

    # Preserve the source's historical numbers and release dates, including
    # historical exceptions to the editor's year constraint.
    rows.each_slice(500) { |batch| PartListEntry.insert_all!(batch) }
    CatalogProgress.current&.add(:entries, rows.size)
    part.touch
  end

  def check_identity!(part, remote)
    return if remote.fetch("id") == part.id && remote.fetch("part_group").fetch("id") == part.part_group_id &&
              remote.fetch("current_number") == part.current_number && remote["sfpartsid"] == part.sfpartsid

    raise "Local part does not match remote part"
  end

  def fetch(path)
    with_retry(path) { request_json(path) }
  end

  def request_json(path)
    uri = URI(CatalogSource.url + path)
    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: uri.is_a?(URI::HTTPS), open_timeout: 10, read_timeout: 120) do |http|
      http.max_retries = 0
      http.get(uri.request_uri, "Accept" => "application/json")
    end
    response.value
    JSON.parse(response.body)
  end

  def absolute_link(path)
    raise "Missing link" unless path.is_a?(String) && path.present?
    url = path.start_with?("/") && !path.start_with?("//") ? CatalogSource.url + path : path
    uri = URI.parse(url)
    raise "Unsupported link" unless uri.is_a?(URI::HTTP) && uri.host.present? && !uri.userinfo
    url
  end

  def transaction
    Part.transaction do
      names = (TABLES + [CatalogImportItem, CatalogSyncState, ActiveStorage::Attachment]).map(&:quoted_table_name).join(", ")
      Part.connection.execute("LOCK TABLE #{names} IN SHARE ROW EXCLUSIVE MODE")
      yield
    end
  end

  def check_target!
    raise "PostgreSQL required" unless Part.connection.adapter_name == "PostgreSQL"
    raise "Target contains local data. Initial import refused." if CatalogImportItem.exists? || CatalogSyncState.exists?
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
             part.attributes.except("id", "part_group_id", "year", "current_number", "created_at", "updated_at", "bio", "price_currency", *Part::OWN_VALUES.keys).values.compact.empty? &&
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
    rows[CatalogImportItem] = []
    source_categories = categories.index_by { |category| category.fetch("id") }
    groups = {}
    parts.each do |p|
      id = p.fetch("id")
      g = p.fetch("part_group")
      gid = g.fetch("id")
      group = { id: gid, title: g.fetch("title"), category_id: g.fetch("category").fetch("id"),
                weight: g["weight"], width: g["width"], height: g["height"], length: g["length"], remarks: g["remarks"] }
      raise "Conflicting group #{gid}" if groups.key?(gid) && groups[gid] != group
      groups[gid] = group
      category = source_categories.fetch(group.fetch(:category_id))
      # Keep API timestamps separate from Rails timestamps. changedate is the
      # later of the item and group updates, not a historical snapshot date.
      rows[CatalogImportItem] << {
        id: id, part_group_id: gid, current_number: p.fetch("current_number"), sfpartsid: p["sfpartsid"],
        source_info: {
          "source" => CatalogSource.url,
          "changedate" => p["changedate"],
          "category" => category.slice("id", "created_at", "updated_at")
        }
      }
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
