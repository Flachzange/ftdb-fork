require "uri"

# One origin per catalog. Reading local data never requires an environment setting.
class CatalogSource < ApplicationRecord
  def self.url
    raw = ENV["FTDB_SOURCE_URL"].to_s.strip
    raise "FTDB_SOURCE_URL fehlt. Bitte die FTDB-Quelle konfigurieren." if raw.empty?
    uri = URI.parse(raw)
    unless uri.is_a?(URI::HTTP) && uri.hostname.present? && uri.port.between?(1, 65535) &&
           !uri.userinfo && !uri.query && !uri.fragment && ["", "/"].include?(uri.path)
      raise URI::InvalidURIError
    end
    uri.host = uri.host.downcase
    uri.path = ""
    uri.to_s
  rescue URI::Error
    raise "FTDB_SOURCE_URL muss eine HTTP(S)-Adresse mit optionalem Port ohne Pfad oder Zugangsdaten sein."
  end

  def self.check!
    configured = url
    previous = where(id: 1).pick(:origin)
    raise "FTDB_SOURCE_URL weicht von der gespeicherten Quelle #{previous} ab." if previous && previous != configured
    configured
  end

  # Called within the same transaction as the first successful write.
  def self.bind!
    insert_all([{ id: 1, origin: url }], unique_by: :id)
    check!
  end

  def self.matches?(uri)
    base = URI.parse(url)
    uri.is_a?(URI::HTTP) && !uri.userinfo && uri.scheme == base.scheme &&
      uri.host&.downcase == base.host && uri.port == base.port
  end
end
