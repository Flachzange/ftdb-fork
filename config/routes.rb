Rails.application.routes.draw do
  mount Rswag::Ui::Engine => '/api-docs'
  mount Rswag::Api::Engine => '/api-docs'
  resources :parts do
    get :overlay
    get :partlist
    get :variants
    get :contained
  end
  # For details on the DSL available within this file, see https://guides.rubyonrails.org/routing.html

  root to: 'parts#index'

  get "/about", to: "application#about"

  # Routes for comtibility with old sites
  match 'details.php' => 'parts#showsfpartsid', via: :get
  match 'ft-article/:id' => 'parts#showFtdb30TicketNumber', via: :get
  match 'search.php' => 'parts#index', via: :get
  match 'tickets' => 'parts#index', via: :get
  match 'binary/:id' => 'parts#attachmentFtdb30TicketNumber', via: :get
end
