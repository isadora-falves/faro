Rails.application.routes.draw do
  devise_for :users

  resources :risks do
    patch :submit_validation, on: :member
    resource :controles, only: [:update], controller: "risk_controls"
  end

  get "matriz" => "risk_matrix#index", as: :risk_matrix
  get "catalogo" => "unified_controls#index", as: :catalogo
  get "auditoria" => "audits#index", as: :audit

  resources :users

  root "dashboard#index"

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check
end
