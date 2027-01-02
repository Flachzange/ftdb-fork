require_relative "boot"
require_relative "ftdb_auth"
require_relative "ftdb_security_headers"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Ftdb
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.2

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w(assets tasks))

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
    config.i18n.available_locales = [:de, :en]
    #config.i18n.default_locale = :de
    config.i18n.fallbacks = [:de]

    # Only an explicit opt-in enables the feed.
    config.x.rss_enabled = ENV.fetch("FTDB_RSS_ENABLED", "false") == "true"
    # Without a setting the description is offered as in the original, except in local mode.
    config.x.api_docs_enabled = ENV.fetch("FTDB_API_DOCS_ENABLED", (!FtdbAuth.local?).to_s) == "true"

    if FtdbAuth.local?
      config.session_store :cookie_store, key: "_ftdb_local", httponly: true,
        secure: Rails.env.production?, same_site: :lax, expire_after: 12.hours
    end
    config.middleware.insert_before 0, FtdbSecurityHeaders
    config.middleware.use FtdbAuth::Gate
    config.middleware.use Rack::Deflater
  end
end
