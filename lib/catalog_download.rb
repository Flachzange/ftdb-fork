require "digest"
require "fileutils"
require "open3"
require "uri"

# Use a private staging directory on the same filesystem as Active Storage.
class CatalogDownload
  include CatalogRequests
  class Unavailable < StandardError; end

  ROOT = Rails.root.join("storage", ".catalog-downloads")
  MIB = 1024 * 1024

  def initialize
    @rate = Integer(ENV.fetch("FTDB_MEDIA_KIB_S", "1024")) * 1024
    @reserve = Integer(ENV.fetch("FTDB_FREE_MIB", "1024")) * MIB
    raise "Invalid download limits" unless @rate.positive? && @reserve.positive?
  end

  def open(source)
    uri = URI.parse(source)
    check_origin!(uri)
    FileUtils.mkdir_p(ROOT, mode: 0o700)
    path = ROOT.join(Digest::SHA256.hexdigest(source) + ".part")
    validator = Pathname.new("#{path}.etag")
    transfer(uri, path, validator)
    reserve!(path.size)
    File.open(path, "rb") { |io| yield io }
    FileUtils.rm_f([path, validator])
  rescue Unavailable
    FileUtils.rm_f([path, validator]) if path
    raise
  end

  private

  def check_origin!(uri)
    return if uri.is_a?(URI::HTTPS) && uri.host == "ft-datenbank.de" && uri.port == 443 && !uri.userinfo

    raise Unavailable, "External or insecure media origin"
  end

  def transfer(uri, path, validator)
    6.times do
      check_origin!(uri)
      redirect = with_retry("media") do
        headers = { "Accept-Encoding" => "identity" }
        if path.file? && path.size.positive? && validator.file?
          headers["Range"] = "bytes=#{path.size}-"
          headers["If-Range"] = validator.read
        end
        location = nil
        request(uri, headers) do |response|
          case response.code
          when "301", "302", "303", "307", "308"
            location = URI.join(uri.to_s, response.fetch("location"))
          when "404", "410"
            raise Unavailable, "HTTP #{response.code}"
          when "416"
            FileUtils.rm_f([path, validator])
            raise EOFError, "Range no longer valid"
          when "200", "206"
            receive(response, headers, path, validator)
          else
            response.value
            raise "Unexpected media response #{response.code}"
          end
        end
        location
      end
      return unless redirect
      uri = redirect
    end
    raise Unavailable, "Too many redirects"
  end

  def request(uri, headers, &block)
    Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 10, read_timeout: 90) do |http|
      http.max_retries = 0
      http.request(Net::HTTP::Get.new(uri.request_uri, headers), &block)
    end
  end

  def receive(response, headers, path, validator)
    etag = response["etag"]
    offset = 0
    if response.code == "206"
      range = /\Abytes (\d+)-(\d+)\/(\d+)\z/.match(response["content-range"].to_s)
      unless range && headers["Range"] && range[1].to_i == path.size && range[2].to_i + 1 == range[3].to_i &&
             (!etag || headers["If-Range"] == etag)
        FileUtils.rm_f([path, validator])
        raise EOFError, "Inconsistent resume response"
      end
      offset = path.size
      total = range[3].to_i
    else
      total = response.content_length
      FileUtils.rm_f([path, validator])
      validator.write(etag) if etag&.match?(/\A"[^"\r\n]+"\z/)
    end

    reserve!([total.to_i * 2 - offset, 0].max)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    next_check = offset
    File.open(path, offset.zero? ? "wb" : "ab", 0o600) do |file|
      response.read_body do |chunk|
        if file.pos + chunk.bytesize >= next_check
          reserve!(file.pos + 2 * chunk.bytesize)
          next_check = file.pos + 8 * MIB
        end
        file.write(chunk)
        delay = (file.pos - offset).fdiv(@rate) - (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started)
        sleep(delay) if delay.positive?
      end
    end
    raise EOFError, "Incomplete media response" if path.size.zero? || (total && total != path.size)
  end

  def reserve!(required)
    output, status = Open3.capture2("df", "-Pk", ROOT.to_s)
    raise "Cannot determine storage capacity" unless status.success?
    available = Integer(output.lines.last.split.fetch(3)) * 1024
    raise "Storage reserve reached. Free space before resuming." if available < required + @reserve
  end
end
