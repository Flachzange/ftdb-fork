# AGENTS.md

Rails 8 app for ft-datenbank.de (Fischertechnik parts database): server-rendered Rails + Vue 3 via jsbundling-rails (webpack), Bootstrap 5, jbuilder JSON API, rswag (OpenAPI), Active Storage (local disk). German is the primary language.

## Commands

- Setup / dev: `bin/setup` (idempotent; finishes by launching `bin/dev`) — `bin/dev` runs foreman with Procfile.dev: `rails server` + `yarn build --watch` + `yarn build:css --watch` + `./bin/i18n-watch` (the last one needs `watchman` installed)
- Frontend build is required: `yarn build` (webpack) and `yarn build:css` (sass) emit to gitignored `app/assets/builds/` — assets do not exist until built
- Locales: edit `config/locales/*.yml`, then regenerate the committed `app/javascript/translations.json` with `bundle exec i18n export` (the dev watch process does this automatically when running)
- Tests:
  - `bundle exec rspec` — main Ruby suite (`spec/`); single file: `bundle exec rspec spec/models/prod_period_spec.rb`
  - `bin/rails test` — Minitest suite (`test/`, thin) — this is what GitLab CI runs
  - `yarn test` — jest for `app/javascript/` (CI runs this first)
  - System tests exist but are not run in CI (need Chrome)
  - `bin/ci` = setup + `bin/bundler-audit` + `rails test` + seed replant; note its `bin/importmap audit` step is stale (no importmap in this app)
- Swagger: `RAILS_ENV=test rails rswag` regenerates `swagger/v1/` from `spec/requests/api/`
- Data: `rake db:importsfpartscsv` (needs `IMPORT_ROOT` env pointing at an SFParts CSV dir), `rake db:importftdb`, `rake db:fixtures:dump` / `db:fixtures:load`
- Ruby: use ≥3.2 (CI: 3.3; Rails 8.1). `.ruby-version` (3.1.2) is stale. Yarn 4 (berry) — use `yarn`, not npm

## Domain model

- `Category` (self-referencing tree) → `PartGroup` (a part and its variants) → `Part` (one variant: colors/language/year/price). `Part` → `PartHistNumber` (number+year history), `ProdPeriod` (from..until, from required), `PartListEntry` (kit BOM), `Attachment` (file or external `link`, optional per part; `part.image` = default image)
- `Part#title` is a **computed** display string (group title + colors + language + number/year) — there is no `title` column on `parts`; `PartGroup#title` is the name
- `Category#full_title` / `all_categories` are Rails.cache'd on `cache_key_with_version` (app/models/category.rb)
- JSON endpoints back the Vue tables: `parts#index/show` (`.json` via jbuilder), `categories#index`; `parts#index` also serves the legacy search routes

## Conventions & quirks

- i18n: locale negotiated per request from `Accept-Language` header (app/controllers/application_controller.rb:10); `de` is the real translation file, `en` is a stub; user-facing strings go through `t()` keys in `config/locales/de.yml` (interpolation style: `"%{name} ..."`)
- Auth: JWT RS256 from the `Authorization` header, decoded in `get_user` (app/helpers/application_helper.rb)
- Legacy compatibility routes exist (`details.php`, `ArticleVariant.aspx`, `ft-article/:id`, `categories.php`, `binary/:id`, ... — config/routes.rb); `categories#showsfpartsid` renders the same views as `show`
- `app/views/categories/show.svg.erb` renders a standalone SVG Gantt timeline at `/categories/:id.svg` (view-only logic, no controller ivars beyond `@category`)
- PDF export via Prawn (app/pdf/part_pdf.rb); prices via money-rails
- Model files carry auto-generated schema comments (annotate gem) — keep them in sync when adding columns
- Databases: SQLite for dev/test (`db/development.sqlite3`, `db/test.sqlite3`), Postgres in production only
