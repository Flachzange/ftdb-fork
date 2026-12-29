# Only the explicit initial import creates these checkpoints.
class CatalogImportItem < ApplicationRecord
  BASELINE = "ftdb:local:initial:v1".freeze

  # Call only inside the detail transaction while holding both row locks.
  # ActiveSnapshot stores local IDs and the original matching attributes for
  # all children. The source API does not expose their historical row IDs.
  def record_baseline!(part)
    return if part.snapshots.exists?(identifier: BASELINE)
    raise "Cannot establish a baseline over local history" if part.snapshots.exists?

    part.create_snapshot!(
      identifier: BASELINE,
      metadata: {
        "origin" => "local_initial_import",
        "source" => CatalogImport::ORIGIN,
        "part_id" => id,
        "part_group_id" => part_group_id,
        "source_info" => source_info
      }
    )
  end
end
