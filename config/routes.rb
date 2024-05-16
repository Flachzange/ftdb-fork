Rails.application.routes.draw do
  mount Rswag::Ui::Engine => '/api-docs'
  mount Rswag::Api::Engine => '/api-docs'
  resources :parts do
    get :overlay
    get :partlist
    get :variants
  end
  # For details on the DSL available within this file, see https://guides.rubyonrails.org/routing.html

  root to: 'parts#index'

  match 'ticket/:id' => 'parts#showsfpartsid', via: :get
end
