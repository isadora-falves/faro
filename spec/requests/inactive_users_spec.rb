require "rails_helper"

RSpec.describe "Usuarios inactivos", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:user) do
    User.create!(email: "u@test.local", password: "Faro#2026", name: "U", role: :viewer,
                 organization: organization)
  end

  def log_in
    post user_session_path, params: { user: { email: user.email, password: "Faro#2026" } }
  end

  it "un usuario activo puede iniciar sesión" do
    log_in
    get root_path
    expect(response).to have_http_status(:ok)
  end

  it "un usuario inactivo no puede iniciar sesión" do
    user.update!(active: false)
    log_in
    expect(flash[:alert]).to eq(I18n.t("devise.failure.inactive"))
    get root_path
    expect(response).to redirect_to(new_user_session_path)
  end

  it "desactivar a un usuario corta su sesión abierta" do
    log_in
    user.update!(active: false)
    get root_path
    expect(response).to redirect_to(new_user_session_path)
  end
end
