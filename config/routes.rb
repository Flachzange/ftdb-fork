Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/*
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest

  if FtdbAuth.local?
    get "/login", to: "sessions#new", as: :login
    post "/login", to: "sessions#create"
    delete "/logout", to: "sessions#destroy", as: :logout
    resource :password, only: [:edit, :update]
    namespace :admin do
      resources :users, only: [:index, :new, :create, :edit, :update]
    end
  end

  if Rails.configuration.x.api_docs_enabled
    mount Rswag::Ui::Engine => '/api-docs'
    mount Rswag::Api::Engine => '/api-docs'
  end

  # For details on the DSL available within this file, see https://guides.rubyonrails.org/routing.html

  # Routes for compatibility with old sites
  match 'details.php' => 'parts#showsfpartsid', via: :get
  match 'ArticleVariant.aspx' => 'parts#showsfpartsid', via: :get
  match 'ft-article/:id' => 'parts#showFtdb30TicketNumber', via: :get
  match 'search.php' => 'parts#index', via: :get
  match 'tickets' => 'parts#index', via: :get
  match 'binary/:id' => 'parts#attachmentFtdb30TicketNumber', via: :get
  match 'categories.php' => 'categories#showsfpartsid', via: :get
  match 'parts/partlistFtdb30TicketNumber/:id' => 'parts#partlistFtdb30TicketNumber', via: :get

  resources :parts do
    get :overlay
    get :partlist
    get :variants
    get :contained
    get :supplements
    get :newpartgroup
    get "showhist/:idx", to: "parts#showhist"
    get "partlisthist/:idx", to: "parts#partlisthist"
    get "movegroup", to: "parts#editmovegroup"
    get :attachments
    patch "movegroup", to: "parts#updatemovegroup"
    delete "restore/:idx", to: "parts#restore"
  end
  resources :categories, only: [:index, :show, :edit, :update]
  resources :my_parts, only: [:index, :create] do
    get :single_parts, on: :collection
  end
  resources :my_kits, only: [:index] do
    collection do
      get :all
      get :table
      get "decades/:decade", action: :decade, as: :decade, constraints: { decade: /\d{3}0/ }
      get "series/:id", action: :series, as: :series, constraints: { id: /\d{1,9}/ }
    end
  end

  resources :kits, only: [:index] do
    collection do
      get "decades/:decade", action: :decade, as: :decade, constraints: { decade: /\d{3}0/ }
      get "years/:year", action: :year, as: :year, constraints: { year: /\d{4}/ }
      get "documents/:section", action: :documents, as: :documents
      get "series", action: :all_series, as: :all_series
      get "series/:id", action: :series, as: :series, constraints: { id: /\d{1,9}/ }
    end
  end

  get "statistics", to: "statistics#index", as: :statistics
  get "data_quality", to: "data_quality#index", as: :data_quality
  get "data_quality/:check", to: "data_quality#show", as: :data_quality_check

  # The tiles need a category of kits. API clients and links with a search term
  # keep getting the article table.
  root to: 'kits#index', constraints: ->(request) { request.query_string.empty? && request.format&.html? && KitCatalog.available? }
  get "/", to: 'parts#index'

  get "/about", to: "application#about"
  get "/token_refresh", to: "application#token_refresh"
end
