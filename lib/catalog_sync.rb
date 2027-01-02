# HTTP reads finish before the write transaction. Only the PostgreSQL catalog
# is transactional. Downloading missing media is a separate, resumable phase.
class CatalogSync < CatalogImport
  def compare!(apply: false, deep: false)
    with_import_lock do
      @items = CatalogImportItem.all.index_by(&:id)
      raise "Complete catalog:details first" if @items.empty? || @items.values.any? { |i| !i.completed_at }
      @progress = CatalogProgress.current
      @progress&.phase("index", 2)
      rows = download_index
      @incoming = rows.fetch(CatalogImportItem).index_by { |row| row.fetch(:id) }
      @source = CatalogIndex.new(rows, remote: true)
      @local = CatalogIndex.read
      @states = CatalogSyncState.all.index_by { |s| [s.kind, s.source_id] }
      @plan = {}
      @detail = {}
      @refresh = Set.new
      recover_baselines if @items.keys.any? { |id| !baseline(Part, id) } || @states.keys.none? { |kind, _| kind == "PartGroup" }
      CatalogIndex::PARENTS.each { |model| compare_model(model) }
      compare_details(deep)
      check_dependencies
      report
      apply_plan if apply
      @plan
    end
  end

  private

  def baseline(model, id)
    @states[[model.name, id]]
  end

  # Older installs retain the original child records in the initial snapshot.
  # Never take the current, possibly edited, local part as its own baseline.
  def recover_baselines
    scope = ActiveSnapshot::Snapshot.where(item_type: "Part", identifier: CatalogImportItem::BASELINE)
    scope.includes(:snapshot_items).find_each(batch_size: 50) do |snap|
      next unless @items.key?(snap.item_id)
      rows = (CatalogIndex::PARENTS + CatalogIndex::CHILDREN).index_with { [] }
      snap.snapshot_items.each do |entry|
        model = rows.keys.find { |m| m.name == entry.item_type }
        rows[model] << entry.object.symbolize_keys if model
      end
      index = CatalogIndex.new(rows)
      [Part, PartGroup].each do |model|
        index[model].each_key do |id|
          @states[[model.name, id]] ||= CatalogSyncState.new(CatalogSyncState.baseline(index, model, id))
        end
      end
    end
    raise "Missing initial snapshots" unless @items.keys.all? { |id| baseline(Part, id) }
    @source[Category].each_key do |id|
      next unless @source.core(Category, id) == @local.local(Category, id)
      @states[["Category", id]] ||= CatalogSyncState.new(CatalogSyncState.baseline(@local, Category, id))
    end
  end

  def compare_model(model)
    @plan[model] = actions = {}
    @source[model].each_key do |id|
      state = baseline(model, id)
      local = @local.local(model, id)
      if !state
        actions[id] = local || (model == Part && @items.key?(id)) ? :conflict : :new
        next
      end
      if !local
        actions[id] = :conflict
        next
      end
      changed = @source.core(model, id) != state.core
      edited = local != state.local
      actions[id] = if edited
                      changed ? :conflict : :local
                    elsif changed
                      :update
                    else
                      :same
                    end
      @refresh << id if model == Part && (state.missing_since || date_changed?(id))
    end
    @states.each_key do |kind, id|
      actions[id] = :missing if kind == model.name && !actions.key?(id)
    end
    (@local[model].keys - actions.keys).each { |id| actions[id] = :local_only }
  end

  def date_changed?(id)
    @items.fetch(id).source_info&.dig("changedate") != @incoming.fetch(id)[:source_info]["changedate"]
  end

  def compare_details(deep)
    actions = @plan.fetch(Part)
    candidates = @source[Part].keys.select do |id|
      deep || @refresh.include?(id) || [:new, :update].include?(actions[id])
    end
    @progress&.phase("compare_details", candidates.size)
    candidates.each_with_index do |id, n|
      @progress&.set(current_id: id)
      entries = fetch("/parts/#{id}/partlist.json")
      links = fetch("/parts/#{id}/attachments.json")
      raise "Invalid detail response for #{id}" unless entries.is_a?(Array) && links.is_a?(Array)
      lines = entries.map do |r|
        component = r.fetch("id")
        amount = r.fetch("amount")
        raise "Invalid amount" unless amount.is_a?(Integer) && amount.positive?
        raise "Invalid component ID" unless component.is_a?(Integer) && component.positive?
        { part_id: id, item_id: component, amount: amount, part_number: r.fetch("part_number") }
      end
      raise "Repeated component for #{id}" unless lines.uniq { |r| r[:item_id] }.size == lines.size
      files = links.map do |r|
        { part_id: id, link: absolute_link(r.fetch("path")), title: r.fetch("title"),
          ftdb30TicketNumber: r["ftdb30TicketNumber"] }
      end
      files = (files + @source.children(Attachment, id)).uniq { |r| r[:link] }
      signature = @source.details(id, lines, files)
      if (state = baseline(Part, id)) && state.details != signature
        actions[id] = :conflict if actions[id] == :local
        actions[id] = :update if actions[id] == :same
      end
      if [:new, :update].include?(actions[id])
        @detail[id] = { lines: lines, files: files, signature: signature }
      end
      @progress&.set(done: n + 1)
    end
  end

  def changes(model)
    @plan[model].select { |_, action| [:new, :update].include?(action) }.keys
  end

  def dependencies(model, id)
    case model.name
    when "Category"
      parent = @source[model][id][:parent_id]
      parent ? [[Category, parent]] : []
    when "PartGroup"
      [[Category, @source[model][id][:category_id]]]
    when "Part"
      [[PartGroup, @source[model][id][:part_group_id]]] +
        @detail.fetch(id)[:lines].map { |row| [Part, row[:item_id]] }
    end
  end

  def check_dependencies
    # Propagate collisions through new parent categories, groups and kits.
    loop do
      blocked = 0
      CatalogIndex::PARENTS.each do |model|
        changes(model).each do |id|
          next if dependencies(model, id).all? { |m, key| [:same, :new, :update, :local].include?(@plan[m][key]) }
          @plan[model][id] = :conflict
          blocked += 1
        end
      end
      break if blocked.zero?
    end
  end

  def report
    summary = {}
    @plan.each do |model, actions|
      summary[model.name] = actions.values.tally
      puts "#{model}: #{summary[model.name]}"
      actions.each do |id, action|
        next if action == :same
        puts "#{model} #{id}: #{action}"
        @progress&.error("#{model} #{id} conflict, skipped") if action == :conflict
      end
    end
    @progress&.set(summary: summary)
  end

  def apply_plan
    @progress&.phase("apply", changes(Part).size)
    transaction do
      # Recheck after network I/O, under locks, before modifying any record.
      now = CatalogIndex.read
      CatalogIndex::PARENTS.each do |model|
        changes(model).each do |id|
          raise "Concurrent edit #{model} #{id}" unless now.local(model, id) == @local.local(model, id)
        end
      end
      @states.each_value { |state| state.save! if state.new_record? }
      apply_parents
      ids = changes(Part)
      ids.each { |id| write_core(Part, id) }
      ids.each_with_index do |id, n|
        write_part(id)
        @progress&.set(done: n + 1)
      end
      ids.each_slice(250) do |batch|
        saved = CatalogIndex.read(batch)
        batch.each { |id| save_base(Part, id, saved, @detail.fetch(id)[:signature]) }
      end
      @refresh.each do |id|
        next unless @plan[Part][id] == :same
        @items.fetch(id).update!(source_info: @incoming.fetch(id)[:source_info])
      end
      @states.each do |(kind, id), state|
        action = @plan.fetch(CatalogIndex::PARENTS.find { |m| m.name == kind }).fetch(id)
        state.update!(missing_since: Time.current) if action == :missing && !state.missing_since
        state.update!(missing_since: nil) if action == :same && state.missing_since
      end
      CatalogIndex::PARENTS.each do |model|
        next unless @plan[model].value?(:new)
        # Never move an existing local sequence backwards.
        seq = model.connection.default_sequence_name(model.table_name, "id")
        model.connection.execute("SELECT setval('#{seq}', GREATEST((SELECT last_value FROM #{seq}), (SELECT MAX(id) FROM #{model.quoted_table_name})))")
      end
    end
  end

  def apply_parents
    pending = changes(Category).to_set
    until pending.empty?
      ready = pending.reject { |id| pending.include?(@source[Category][id][:parent_id]) }
      raise "Category cycle" if ready.empty?
      ready.each { |id| write_core(Category, id) }
      pending.subtract(ready)
    end
    changes(PartGroup).each { |id| write_core(PartGroup, id) }
  end

  # update_all skips the callback in Category that renews cached titles.
  def touch_subcategories(id)
    Category.where(id: Category.find(id).all_categories.map(&:id)).update_all(updated_at: Time.current)
  end

  def write_core(model, id)
    row = @source[model].fetch(id)
    if @plan[model][id] == :new
      model.insert_all!([row])
    else
      model.where(id: id).update_all(row.except(:id).merge(updated_at: Time.current))
      touch_subcategories(id) if model == Category
    end
    save_base(model, id, @source) unless model == Part
  end

  def save_base(model, id, index, details = nil)
    state = baseline(model, id) || CatalogSyncState.new(kind: model.name, source_id: id)
    state.update!(core: @source.core(model, id), local: index.local(model, id), details: details, missing_since: nil)
  end

  def write_part(id)
    part = Part.find(id)
    detail = @detail.fetch(id)
    reconcile(PartHistNumber, id, @source.children(PartHistNumber, id), [:year, :number])
    reconcile(ProdPeriod, id, @source.children(ProdPeriod, id), [:from])
    reconcile(PartListEntry, id, detail[:lines], [:item_id])
    # Never purge an existing file when its source URL disappears.
    detail[:files].each do |row|
      file = part.attachments.find_or_initialize_by(link: row.fetch(:link))
      file.assign_attributes(row.slice(:title, :ftdb30TicketNumber))
      file.save! if file.changed?
    end
    link = @source.image(id)
    part.update_columns(image_id: link && part.attachments.find_by!(link: link).id, updated_at: Time.current)
    item = @items[id] || CatalogImportItem.new(id: id)
    item.update!(@incoming.fetch(id).except(:id).merge(completed_at: Time.current))
    if @plan[Part][id] == :new
      item.record_baseline!(part.reload)
    else
      part.reload.create_snapshot!(metadata: { "origin" => "catalog_sync", "source_info" => item.source_info })
    end
  end

  def reconcile(model, id, rows, keys)
    existing = model.where(part_id: id).to_a.group_by { |obj| keys.map { |key| obj[key] } }
    insert = []
    rows.each do |row|
      current = existing[row.values_at(*keys)]&.shift
      if current
        current.update_columns(row.merge(updated_at: Time.current)) unless row.all? { |key, value| current[key] == value }
      else
        insert << row
      end
    end
    model.where(id: existing.values.flatten.map(&:id)).delete_all
    model.insert_all!(insert) if insert.any?
  end
end
