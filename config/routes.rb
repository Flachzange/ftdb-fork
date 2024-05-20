# TODO: https://ft-datenbank.de/binary/2810 (image of differential gear) or https://ft-datenbank.de/binary/7295 (hobby booklet)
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

  match 'ticket/:id' => 'parts#showsfpartsid', via: :get
  match 'details.php' => 'parts#showsfpartsid', via: :get
  match 'ft-article/:id' => 'parts#showFtdb30TicketNumber', via: :get
  match 'search.php' => 'parts#index', via: :get
  match 'tickets' => 'parts#index', via: :get

  get "/about", to: "application#about"
end
