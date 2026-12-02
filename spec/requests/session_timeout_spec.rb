require "rails_helper"

RSpec.describe "Caducidad de la sesión por inactividad", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) do
    User.create!(email: "u@test.local", password: "Faro#2026", name: "U", role: :viewer,
                 organization: Organization.create!(name: "Org"))
  end

  before do
    post user_session_path, params: { user: { email: user.email, password: "Faro#2026", remember_me: "1" } }
  end

  after { travel_back }

  it "por defecto caduca a los 30 minutos" do
    expect(Devise.timeout_in).to eq(30.minutes)
    expect(User.timeout_in).to eq(30.minutes)
  end

  it "la sesión sigue activa si hay actividad antes de 30 minutos" do
    travel 29.minutes
    get root_path
    expect(response).to have_http_status(:ok)

    travel 29.minutes # cuenta desde la última petición
    get risks_path
    expect(response).to have_http_status(:ok)
  end

  # Devise primero vuelve a la página pedida y esta, sin sesión, lleva al login
  def follow_to_login
    follow_redirect! while response.redirect? && response.location != new_user_session_url
    expect(response).to redirect_to(new_user_session_path)
    follow_redirect!
  end

  it "tras 30 minutos sin actividad vuelve al login con el aviso" do
    travel 31.minutes
    get risks_path
    follow_to_login
    expect(response.body).to include("Tu sesión ha caducado por inactividad. Inicia sesión de nuevo.")
  end

  it "el plazo es configurable" do
    allow(User).to receive(:timeout_in).and_return(5.minutes)
    travel 6.minutes
    get risks_path
    follow_to_login
    expect(response.body).to include("Tu sesión ha caducado por inactividad")
  end

  it "la caducidad vale para todos: no hay «Recordarme» que la evite" do
    expect(User.devise_modules).not_to include(:rememberable)
    expect(cookies["remember_user_token"]).to be_blank

    get new_user_session_path
    expect(response.body).not_to include("remember_me")
  end
end
