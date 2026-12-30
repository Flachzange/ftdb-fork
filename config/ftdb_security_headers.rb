# frozen_string_literal: true

# Wrap static responses and early authentication responses as well as controllers.
class FtdbSecurityHeaders
  # Vue compiles existing in-page templates. PrimeVue injects styles at runtime.
  POLICY = [
    "default-src 'self'", "base-uri 'self'", "object-src 'none'",
    "frame-ancestors 'self'", "form-action 'self'",
    "script-src 'self' 'unsafe-eval'", "style-src 'self' 'unsafe-inline'",
    "img-src 'self' data: blob: https:", "font-src 'self' data:",
    "media-src 'self' blob: https:", "connect-src 'self'"
  ].join("; ").freeze

  def initialize(app, settings = ENV)
    @app = app
    flag = settings.fetch("FTDB_SECURITY_HEADERS", FtdbAuth.local?.to_s)
    raise ArgumentError, "Invalid FTDB_SECURITY_HEADERS" unless %w[true false].include?(flag)

    mode = settings.fetch("FTDB_CSP_MODE", "report")
    raise ArgumentError, "Invalid FTDB_CSP_MODE" unless %w[off report enforce].include?(mode)

    @enabled = flag == "true"
    @policy_header = {
      "report" => "content-security-policy-report-only",
      "enforce" => "content-security-policy"
    }[mode]
  end

  def call(env)
    status, headers, body = @app.call(env)
    return [status, headers, body] unless @enabled

    headers = headers.dup
    headers["referrer-policy"] = "same-origin"
    headers["permissions-policy"] = "camera=(), microphone=(), geolocation=()"
    headers["x-frame-options"] ||= "SAMEORIGIN"
    headers["x-content-type-options"] ||= "nosniff"
    if @policy_header && headers["content-type"].to_s.start_with?("text/html")
      headers[@policy_header] ||= @policy_header.end_with?("-report-only") ? "#{POLICY}; report-to ftdb" : POLICY
    end
    [status, headers, body]
  end
end
