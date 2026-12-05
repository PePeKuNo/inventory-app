Rails.application.routes.draw do
  devise_for :users, controllers: { omniauth_callbacks: "users/omniauth_callbacks" }

  root "home#index"
  get "search", to: "search#index"
  get "privacy", to: "home#privacy"
  resource :preference, only: :update

  resources :users, only: %i[index show] do
    resource :salesforce_profile, only: %i[new create]
  end
  resources :support_tickets, only: :create
  resources :tags, only: :index

  resources :inventories, except: :index do
    collection { delete :bulk_destroy }
    member do
      post :custom_id_preview
      post :api_token
    end

    resources :items, only: %i[index new create show update] do
      collection { delete :bulk_destroy }
      resource :like, only: %i[create destroy]
    end
    resources :comments, only: :create
    resources :accesses, only: :create do
      collection { delete :bulk_destroy }
    end
  end

  namespace :admin do
    resources :users, only: :index do
      collection do
        patch :bulk_update
        delete :bulk_destroy
      end
    end
  end

  # Read-only API for external apps (Odoo): one inventory's aggregates, by its token.
  namespace :api do
    resource :inventory, only: :show
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
