require "time"

class CatalogHistory < CatalogImport
  def run!(entries)
    with_import_lock do
      raise "Empty history index" unless entries.is_a?(Array) && entries.any?
      eligible = CatalogImportItem.where.not(completed_at: nil).joins("INNER JOIN parts ON parts.id = catalog_import_items.id").pluck("catalog_import_items.id").to_set
      stored = CatalogRevision.pluck(:part_id, :source_index, :effective_at).to_h { |id, idx, time| [[id, idx], time] }
      queue = {}
      entries.each do |row|
        id, idx, time = row.values_at("part_id", "idx", "created_at")
        raise "Invalid part or index" unless id.is_a?(Integer) && id.positive? && idx.is_a?(Integer) && idx.between?(0, 2147483647)
        raise "Complete import for part #{id} first" unless eligible.include?(id)
        key = [id, idx]
        raise "Duplicate revision #{key}" if queue.key?(key)
        if time
          raise "Timestamp needs timezone" unless time.is_a?(String) && time.match?(/(Z|[+-]\d\d:\d\d)\z/)
          time = Time.iso8601(time).utc.floor(6)
          raise "Source index shifted #{key}" if stored[key] && stored[key] != time
        end
        queue[key] = time
      end

      progress = CatalogProgress.current
      progress&.phase("history", queue.size)
      queue.each_with_index do |((id, idx), time), n|
        progress&.set(current_id: id, source_index: idx)
        if stored.key?([id, idx])
          if time && !stored[[id, idx]]
            CatalogRevision.find_by!(part_id: id, source_index: idx).update!(effective_at: time)
          end
          progress&.add(:duplicates)
        else
          archive(id, idx, time)
          progress&.add(:downloaded)
        end
        progress&.set(done: n + 1)
      end
      puts "History: #{queue.size} checked, #{CatalogRevision.count} archived"
    end
  end

  private

  def archive(id, idx, time)
    article = fetch("/parts/#{id}/showhist/#{idx}.json")
    raise "Unexpected article #{id}/#{idx}" unless article.is_a?(Hash) && article["id"] == id && article["part_group"].is_a?(Hash)
    components = fetch("/parts/#{id}/partlisthist/#{idx}.json")
    unless components.is_a?(Array) && components.all? { |c| c.is_a?(Hash) && c["id"].is_a?(Integer) && c.key?("amount") }
      raise "Unexpected parts list #{id}/#{idx}"
    end
    CatalogRevision.create!(part_id: id, source_index: idx, effective_at: time, article: article, components: components)
  end
end
