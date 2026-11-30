Rails.application.routes.draw do
  devise_for :users
  resource :password_expiration, only: %i[edit update], path: "contrasena-caducada"

  # Sin destroy: los riesgos se archivan
  resources :risks, except: :destroy do
    member do
      patch :archive
      patch :unarchive
    end
    patch :submit_validation, on: :member
    resource :controles, only: [:update], controller: "risk_controls"
  end

  get "matriz" => "risk_matrix#index", as: :risk_matrix
  get "catalogo" => "unified_controls#index", as: :catalogo
  get "auditoria" => "audits#index", as: :audit

  resources :users

  # «activos» y no «assets»: /assets y asset_path son del pipeline de recursos estáticos
  resources :assets, path: "activos", as: "activos", only: %i[index new create edit update]
  resources :asset_types, path: "tipos-de-activo", only: %i[create update destroy]

  resources :notifications, only: [:index], path: "notificaciones" do
    patch :read, on: :member
    patch :read_all, on: :collection
  end

  root "dashboard#index"

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check
end
