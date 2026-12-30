require "json"
require "time"
require "open3"

# A single writer for this storage mount. No database access from the timer.
class CatalogProgress
  ROOT = Rails.root.join("storage")
  STATUS = ROOT.join("catalog-status.json")
  ERRORS = ROOT.join("catalog-errors.log")

  def self.current
    Thread.current[:catalog_progress]
  end

  def self.run(task, &block)
    File.open(ROOT.join(".catalog-run.lock"), "w", 0o600) do |lock|
      raise "Another catalog task is running" unless lock.flock(File::LOCK_EX | File::LOCK_NB)
      Thread.current[:catalog_progress] = new(task)
      current.run(&block)
    ensure
      Thread.current[:catalog_progress] = nil
    end
  end

  def initialize(task)
    @start = clock
    @mutex = Mutex.new
    @condition = ConditionVariable.new
    @status = { task: task, started_at: Time.now.utc.iso8601, state: "running",
                bytes: 0, retries: 0, errors: 0, duplicates: 0, downloaded: 0, phases: [] }
    phase("start", 0)
  end

  def run
    $stdout.sync = true
    timer = Thread.new do
      @mutex.synchronize do
        until @stop
          @condition.wait(@mutex, 30)
          publish unless @stop
        end
      end
    end
    result = yield
    @mutex.synchronize { @status[:state] = "finished" }
    result
  rescue StandardError, Interrupt => e
    error("#{e.class}: #{e.message}")
    raise
  ensure
    @mutex.synchronize do
      @stop = true
      @condition.signal
      @status[:state] = "failed" if @status[:state] == "running"
      publish
    end
    timer&.join
  end

  def phase(name, total, completed = 0)
    @mutex.synchronize do
      if @status[:phase] && @status[:phase] != "start"
        @status[:phases] << @status.slice(:phase, :done, :total).merge(seconds: (clock - @phase_start).round)
      end
      @phase_start = clock
      @media_start = @phase_start if name == "media"
      @samples = [[@phase_start, completed]]
      @status.merge!(phase: name, done: completed, total: total, current_id: nil)
      publish
    end
  end

  def set(**values)
    @mutex.synchronize { @status.merge!(values) }
  end

  def add(key, count = 1)
    @mutex.synchronize { @status[key] = @status.fetch(key, 0) + count }
  end

  def error(message)
    @mutex.synchronize do
      @status[:errors] += 1
      clean = message.to_s.gsub(%r{https?://\S+}, "[URL]").gsub(/[\r\n]/, " ")[0, 500]
      File.open(ERRORS, "a", 0o600) do |f|
        f.puts "#{Time.now.utc.iso8601} #{@status[:task]} #{@status[:phase]} id=#{@status[:current_id]} #{clean}"
      end
    end
  end

  private

  def clock
    Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end

  def publish
    now = clock
    done, total = @status.values_at(:done, :total)
    @samples << [now, done]
    @samples.shift while @samples.size > 2 && @samples[1][0] <= now - 300
    seconds = now - @samples.first[0]
    delta = done - @samples.first[1]
    eta = (seconds * (total - done) / delta).round if delta.positive?
    elapsed = now - @start
    disk, result = Open3.capture2("df", "-Pk", ROOT.to_s)
    free = disk.lines.last.split[3].to_i * 1024 if result.success?
    @status.merge!(updated_at: Time.now.utc.iso8601, elapsed_s: elapsed.round,
                   percent: total.positive? ? (100.0 * done / total).round(2) : nil,
                   eta_s: total.positive? && done == total ? 0 : eta, free_bytes: free,
                   mib_per_s: (@status[:bytes] / [elapsed, 0.001].max / 1_048_576).round(3))
    @status[:mib_per_s] = (@status[:bytes] / [now - @media_start, 0.001].max / 1_048_576).round(3) if @media_start
    @status[:downloaded_gib] = (@status[:bytes] / 1_073_741_824.0).round(3)
    @status[:free_gib] = (free / 1_073_741_824.0).round(2) if free
    tmp = ROOT.join(".catalog-status-#{Process.pid}.tmp")
    File.open(tmp, "w", 0o600) { |file| file.puts JSON.pretty_generate(@status) }
    File.rename(tmp, STATUS)
    puts "#{@status[:task]} #{@status[:phase]} #{done}/#{total} (#{@status[:percent] || "–"} %) " \
         "Laufzeit #{duration(elapsed)} | Rest #{duration(@status[:eta_s])} | " \
         "#{@status[:downloaded_gib]} GiB, #{@status[:mib_per_s]} MiB/s | frei #{@status[:free_gib]} GiB | " \
         "Duplikate #{@status[:duplicates]} | Fehler #{@status[:errors]} | Wiederholungen #{@status[:retries]}"
    puts @status.to_json if @status[:state] != "running"
  end

  def duration(seconds)
    return "–" unless seconds
    hours, remainder = seconds.round.divmod(3600)
    format("%02d:%02d:%02d", hours, *remainder.divmod(60))
  end
end
