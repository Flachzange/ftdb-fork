require "set"
require "digest"
require "marcel"

class CatalogMedia
  include CatalogRequests
  TYPES = %w[image/jpeg image/png image/webp image/gif image/tiff image/bmp image/avif
             application/pdf application/zip video/mp4 video/x-flv video/x-msvideo video/avi].freeze

  def initialize(download: CatalogDownload.new)
    @download = download
  end

  def self.scope
    Attachment.where(part_id: CatalogImportItem.select(:id)).where.not(link: [nil, ""])
  end

  def self.status
    local = 0
    total = 0
    scope.with_attached_file.find_each do |attachment|
      total += 1
      blob = attachment.file.blob
      local += 1 if blob && blob.service.exist?(blob.key)
    end
    puts "Media: #{local}/#{total} local, #{total - local} missing"
    total - local
  end

  def run!
    with_import_lock do
      raise "No catalog checkpoints" unless CatalogImportItem.exists?
      files = self.class.scope.with_attached_file
      @urls = {}
      @contents = {}
      ready = Set.new
      files.find_each do |attachment|
        blob = attachment.file.blob
        next unless blob && blob.metadata["catalog_sha256"] && blob.service.exist?(blob.key)

        ready << attachment.id
        @urls[attachment.link] = blob
        @contents[blob.metadata.fetch("catalog_sha256")] = blob
      end

      failures = 0
      total = files.count
      progress = CatalogProgress.current
      progress&.phase("media", total, ready.size)
      checked = ready.size
      files.find_each.with_index(1) do |attachment, index|
        next if ready.include?(attachment.id)
        checked += 1
        progress&.set(current_id: attachment.id)
        localize(attachment)
        puts "Media checked: #{index}/#{total}" if index % 25 == 0
      rescue CatalogDownload::Unavailable => e
        warn "Attachment #{attachment.id} (part #{attachment.part_id}): #{e.message}"
        progress&.error("Part #{attachment.part_id}: #{e.message}")
        failures += 1
      ensure
        progress&.set(done: checked)
      end
      puts "Media checked: #{total}, unavailable: #{failures}"
      raise "#{failures} media files unavailable. Links retained." if failures.positive?
    end
  end

  private

  def localize(attachment)
    current = attachment.file.blob
    return if current && current.service.exist?(current.key)
    source = attachment.link
    if current
      restore(current, source)
      return
    end

    CatalogProgress.current&.add(:duplicates) if @urls.key?(source)
    blob = @urls[source] || download_blob(source)
    attachment.with_lock do
      raise "Source changed during download" unless attachment.link == source
      return if attachment.file.attached?
      attachment.file.attach(blob)
      attachment.save!
      attachment.touch
    end
    @urls[source] = blob
  end

  # Recover a lost file only when it matches the previously imported content.
  def restore(blob, source)
    digest = blob.metadata["catalog_sha256"]
    raise CatalogDownload::Unavailable, "Missing local upload, no import checksum" unless digest
    @download.open(source) do |io|
      unless digest == Digest::SHA256.file(io.path).hexdigest
        raise CatalogDownload::Unavailable, "Source content changed"
      end
      blob.service.upload(blob.key, io, checksum: blob.checksum)
    end
  end

  def download_blob(source)
    blob = nil
    @download.open(source) do |io|
      digest = Digest::SHA256.file(io.path).hexdigest
      type = Marcel::MimeType.for(io)
      raise CatalogDownload::Unavailable, "Unsupported file type #{type}" unless TYPES.include?(type)
      io.rewind
      name = URI::DEFAULT_PARSER.unescape(File.basename(URI.parse(source).path))
      CatalogProgress.current&.add(:downloaded)
      CatalogProgress.current&.add(:duplicates) if @contents.key?(digest)
      blob = @contents[digest] ||= ActiveStorage::Blob.create_and_upload!(
        io: io, filename: name, content_type: type, identify: false,
        metadata: { "catalog_sha256" => digest }
      )
    end
    blob
  end
end
