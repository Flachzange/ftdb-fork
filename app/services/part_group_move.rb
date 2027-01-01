class PartGroupMove
  def self.call(part, target_id:, copy_remarks:, user:)
    part.with_lock do
      source = part.part_group
      ids = [source.id, target_id].compact
      groups = PartGroup.where(category_id: source.category_id, id: ids).order(:id).lock.index_by(&:id)
      source = groups.fetch(source.id)
      target = if target_id.to_s == "0"
        source.dup.tap { |group| group.update!(title: "#{source.title}(1)") }
      else
        groups[target_id.to_s.to_i] || raise(ActiveRecord::RecordNotFound)
      end
      next if source == target

      if part.alternative_title.blank? && source.title != target.title
        part.alternative_title = source.title
      end
      if copy_remarks && (shared = source.shared_text(target)).present?
        note = shared.strip
        existing = [part.remarks, target.remarks].compact_blank
        unless existing.any? { |text| "\n\n#{text.strip}\n\n".include?("\n\n#{note}\n\n") }
          part.remarks = [shared, part.remarks.presence].compact.join("\n\n")
        end
      end

      part.update!(part_group: target)
      # Kits keep showing the remaining revisions. Without any, the link follows.
      PartSupplement.repoint(part, source.id)
      source.destroy! unless Part.exists?(part_group_id: source.id)
      part.create_snapshot!(user: user)
    end
  end
end
