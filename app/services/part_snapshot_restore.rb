# A PartGroup is a shared parent, not an owned child. Snapshot#restore!
# would destroy the current group (including siblings) before restoring it.
class PartSnapshotRestore
  class Conflict < StandardError; end

  OWNED = {
    "hist_numbers" => PartHistNumber,
    "prod_periods" => ProdPeriod,
    "part_list" => PartListEntry,
    "supplements" => PartSupplement,
    "attachments" => Attachment
  }.freeze

  def initialize(part, snapshot)
    @part = part
    @snapshot = snapshot
  end

  def call
    @part.with_lock(requires_new: true) do
      original_id = @part.part_group_id
      items = @snapshot.snapshot_items.to_a
      root = items.find { |item| item.child_group_name.nil? }
      raise Conflict unless root&.item_type == "Part" && root.item_id == @part.id
      raise Conflict unless items.count { |item| item.child_group_name == "part_group" } == 1
      saved, children = @snapshot.fetch_reified_items(readonly: false)
      group = children["part_group"]&.first
      raise Conflict unless saved.is_a?(Part) && saved.id == @part.id
      raise Conflict unless group.is_a?(PartGroup) && group.id && group.id == saved.part_group_id

      groups = PartGroup.where(id: [original_id, group.id]).order(:id).lock.index_by(&:id)
      known = items.find { |item| item.child_group_name == "part_group" }.object.keys
      restore_group(group, groups[group.id], known)
      # Do not run full Part validations here: their callbacks write to containing kits.
      raise Conflict if saved.variant_conflict?
      restore_children(items, root)
      @part.reload
      raise Conflict unless @part.part_group_id == group.id

      # Do not run dependent: :destroy, even if a concurrent assignment occurs.
      if original_id != group.id && !Part.exists?(part_group_id: original_id)
        PartGroup.where(id: original_id).delete_all
      end
    end
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique,
         ActiveRecord::InvalidForeignKey, ActiveRecord::RecordNotDestroyed
    raise Conflict
  end

  private

  # Columns that older snapshots do not know cannot contradict them.
  def restore_group(saved, current, known)
    if current
      fields = (PartGroup.column_names & known) - %w[created_at updated_at]
      values = saved.attributes.slice(*fields)
      return if current.attributes.slice(*fields) == values
      # Without other variants the group only describes this article.
      raise Conflict if @part.part_group_id != current.id || current.variants.where.not(id: @part.id).exists?
      current.update!(values)
    else
      # Recreate the parent before assigning its foreign key. Normal group
      # validation rejects a name already taken by a different group.
      saved.save!
    end
  end

  def restore_children(items, root)
    owned = items.reject { |item| item == root || item.child_group_name == "part_group" }
    owned.each do |item|
      model = OWNED.fetch(item.child_group_name) { raise Conflict }
      raise Conflict unless item.item_type == model.name && item.object["id"] == item.item_id
      raise Conflict unless item.object["part_id"] == @part.id
      current = model.lock.find_by(id: item.item_id)
      raise Conflict if current && current.part_id != @part.id
    end

    OWNED.each do |name, model|
      keep = owned.select { |item| item.child_group_name == name }.map(&:item_id)
      # Snapshots do not record empty collections. Older ones predate the links,
      # so keep the current links instead of guessing that there were none.
      next if name == "supplements" && keep.empty?
      model.where(part_id: @part.id).where.not(id: keep).lock.each(&:destroy!)
    end
    # Older snapshots lack the column. Use the same group fallback we checked
    # above instead of retaining a name assigned after the snapshot.
    root.item.alternative_title = nil unless root.object.key?("alternative_title")
    root.restore_item!
    owned.each(&:restore_item!)
  end
end
