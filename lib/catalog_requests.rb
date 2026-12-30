require "net/http"
require "time"

module CatalogRequests
  private

  def with_import_lock
    CatalogSource.check!
    Part.connection_pool.with_connection do |db|
      raise "Catalog import already running" unless db.select_value("SELECT pg_try_advisory_lock(42701, 1)")
      begin
        yield
      ensure
        db.execute("SELECT pg_advisory_unlock(42701, 1)")
      end
    end
  end

  def request_delay
    @request_delay ||= begin
      ms = ENV.fetch("FTDB_REQUEST_DELAY_MS", "250")
      raise "FTDB_REQUEST_DELAY_MS must be a non-negative integer" unless ms.match?(/\A[0-9]+\z/)
      ms.to_i / 1000.0
    end
  end

  def with_retry(label, pace: true)
    interval = pace ? request_delay : 0
    attempts = 0
    begin
      sleep(interval) if @requested && interval.positive?
      @requested = true
      attempts += 1
      yield
    rescue Net::OpenTimeout, Net::ReadTimeout, Errno::ETIMEDOUT, EOFError, Errno::ECONNRESET, Net::HTTPBadResponse,
           Net::HTTPClientException, Net::HTTPFatalError => e
      response = e.response if e.respond_to?(:response)
      raise if attempts >= 3 || (response && !%w[408 429 500 502 503 504].include?(response.code))

      delay = 5 * attempts
      if (header = response&.[]("Retry-After"))
        wait = header.match?(/\A\d+\z/) ? header.to_i : (Time.httpdate(header) - Time.now).ceil
        delay = [delay, wait].max
      end
      raise if delay > 300
      CatalogProgress.current&.add(:retries)
      warn "Retrying #{label} after #{delay}s"
      sleep(delay)
      retry
    end
  end
end
