class CatalogSyncState < ApplicationRecord
  def self.baseline(index, model, id)
    { kind: model.name, source_id: id, core: index.core(model, id),
      local: index.local(model, id), details: (index.details(id) if model == Part) }
  end

  def self.seed!(rows)
    index = CatalogIndex.new(rows, remote: true)
    [Category, PartGroup].each do |model|
      index[model].keys.each_slice(500) do |ids|
        insert_all!(ids.map { |id| baseline(index, model, id) })
      end
    end
  end

  def self.complete!(id)
    return if exists?(kind: "Part", source_id: id)
    create!(baseline(CatalogIndex.read([id]), Part, id))
  end
end
