# The local UI uploads via the authenticated parts form. Disable unused
# standalone upload actions, including writes to the local disk service.
if FtdbAuth.local?
  Rails.application.config.to_prepare do
    ActiveStorage::DirectUploadsController.prepend_before_action(only: :create) { head :forbidden }
    ActiveStorage::DiskController.prepend_before_action(only: :update) { head :forbidden }
  end
end
