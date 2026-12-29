require "digest"

# Canonical catalog values, independent of Rails timestamps and local child IDs.
class CatalogIndex
  FIELDS = {
    Category => %i[id parent_id title remarks sfpartsid],
    PartGroup => %i[id category_id title remarks weight width length height],
    Part => %i[id part_group_id current_number year color1 color2 color3 language bio
               remarks sfpartsid ftdb30TicketNumber model_count price_currency price_cents base_price],
    PartHistNumber => %i[part_id year number],
    ProdPeriod => %i[part_id from until],
    PartListEntry => %i[part_id item_id amount part_number],
    Attachment => %i[part_id link title ftdb30TicketNumber]
  }.freeze
  CHILDREN = [PartHistNumber, ProdPeriod, PartListEntry, Attachment].freeze
  PARENTS = [Category, PartGroup, Part].freeze

  def self.read(ids = nil)
    rows = {}
    FIELDS.each do |model, fields|
      scope = model.all
      scope = scope.where((CHILDREN.include?(model) ? :part_id : :id) => ids) if ids
      keys = fields.dup
      keys << :image_id if model == Part
      keys << :id if model == Attachment
      rows[model] = scope.pluck(*keys).map { |values| keys.zip(values).to_h }
    end
    new(rows)
  end

  def initialize(rows, remote: false)
    @parents = {}
    @children = {}
    PARENTS.each do |model|
      @parents[model] = rows.fetch(model).index_by { |row| row.fetch(:id) }
      raise "Duplicate #{model} IDs" unless @parents[model].size == rows[model].size
    end
    CHILDREN.each { |model| @children[model] = rows.fetch(model, []).group_by { |row| row.fetch(:part_id) } }
    @remote = remote
  end

  def [](model)
    @parents.fetch(model)
  end

  def children(model, id)
    @children.fetch(model).fetch(id, [])
  end

  def image(id)
    links = children(Attachment, id)
    photo = @remote ? links.first : links.find { |row| row[:id] == self[Part].fetch(id)[:image_id] }
    photo&.fetch(:link)
  end

  def core(model, id)
    row = self[model].fetch(id)
    data = [values(model, row)]
    if model == Part
      data << image(id)
      [PartHistNumber, ProdPeriod].each { |m| data << collection(m, children(m, id)) }
    end
    digest(data)
  end

  def details(id, entries = children(PartListEntry, id), links = children(Attachment, id))
    digest([collection(PartListEntry, entries), collection(Attachment, links)])
  end

  def local(model, id)
    return unless self[model].key?(id)
    model == Part ? digest([core(model, id), details(id)]) : core(model, id)
  end

  def digest(data)
    Digest::SHA256.hexdigest(JSON.generate(data))
  end

  private

  def collection(model, rows)
    rows.map { |row| JSON.generate(values(model, row)) }.sort
  end

  def values(model, row)
    FIELDS.fetch(model).map do |field|
      value = model.type_for_attribute(field.to_s).cast(row[field])
      value.is_a?(BigDecimal) ? value.to_s("F") : value
    end
  end
end
