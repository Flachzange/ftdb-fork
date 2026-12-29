source 'https://rubygems.org'
git_source(:github) { |repo| "https://github.com/#{repo}.git" }

# Bundle edge Rails instead: gem 'rails', github: 'rails/rails', branch: 'main'
gem 'rails', '~> 8.0'
# Use Puma as the app server
gem 'puma'
gem 'jsbundling-rails'
gem 'cssbundling-rails'
gem 'propshaft'
# Build JSON APIs with ease. Read more: https://github.com/rails/jbuilder
gem 'jbuilder'
# Use Redis adapter to run Action Cable in production
# gem 'redis', '~> 4.0'
# Use Active Model has_secure_password
# gem 'bcrypt', '~> 3.1.7'

# Use Active Storage variant
# gem 'image_processing', '~> 1.2'

# Reduces boot times through caching; required in config/boot.rb
gem 'bootsnap', require: false

gem 'will_paginate'

gem 'rswag-api'
gem 'rswag-ui'

gem "i18n-js"

# image preview
gem 'image_processing'
gem 'ruby-vips', '~> 2.3', require: false

# replaces nested_form
gem 'stimulus-rails'
gem 'rondo_form'

gem 'jwt'

gem 'active_snapshot'

# Display performance information such as SQL time and flame graphs for each request in your browser.
# Can be configured to work on production as well see: https://github.com/MiniProfiler/rack-mini-profiler/blob/master/README.md
gem 'rack-mini-profiler'

gem 'prawn'
gem 'money-rails'

group :development, :test do
  # Use sqlite3 as the database for Active Record
  gem 'sqlite3'
  gem 'rspec-rails'
  # Generate OpenApi: RAILS_ENV=test rails rswag
  gem 'rswag-specs'
end

group :development do
  # Call 'byebug' anywhere in the code to stop execution and get a debugger console
  gem 'byebug', platforms: [:mri, :mingw, :x64_mingw]
  # Access an interactive console on exception pages or by calling 'console' anywhere in the code.
  gem 'web-console'
  gem 'listen'
  # Spring speeds up development by keeping your application running in the background. Read more: https://github.com/rails/spring
  gem 'spring'
  # Patch-level verification for bundler with 'bundle exec bundle audit check --update'
  gem 'bundler-audit'
  # Annotate Rails classes with schema and routes info -> adds comments. Usage: bundle exec annotate --models
  gem 'annotate'
end

group :test do
  # Adds support for Capybara system testing and selenium driver
  gem 'capybara'
  gem 'selenium-webdriver'
end

group :production do
  # Use postgresql as the database for Active Record
  gem 'pg'
end

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem 'tzinfo-data', platforms: [:mingw, :mswin, :x64_mingw, :jruby]
