require "rails_helper"

RSpec.describe "Longitud mínima de la contraseña", type: :request do
  let(:organization) { Organization.create!(name: "Org") }
  let(:admin) do
    User.create!(email: "admin@test.local", password: "Faro#2026", name: "Admin", role: :admin,
                 organization: organization)
  end
  # Cuenta anterior a la política: contraseña de 6 caracteres
  let(:legacy) do
    User.new(email: "legacy@test.local", password: "abc123", name: "Antigua", role: :viewer,
             organization: organization).tap { |u| u.save!(validate: false) }
  end

  def create_user(password)
    post users_path, params: { user: { name: "N", email: "n@test.local", role: "viewer",
                                       password: password, password_confirmation: password } }
  end

  before { sign_in admin }

  it "rechaza una contraseña nueva de 7 caracteres, con el error en español" do
    create_user("A" * 7)
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Contraseña debe tener al menos 8 caracteres")
    expect(User.find_by(email: "n@test.local")).to be_nil
  end

  it "acepta una contraseña de 8 caracteres" do
    create_user("Aa#aaaaa")
    expect(User.find_by(email: "n@test.local")).to be_present
  end

  it "el formulario indica el mínimo" do
    get new_user_path
    expect(response.body).to include("Mínimo 8 caracteres")
  end

  describe "cuentas existentes con contraseña más corta" do
    it "siguen pudiendo iniciar sesión" do
      sign_out admin
      post user_session_path, params: { user: { email: legacy.email, password: "abc123" } }
      get root_path
      expect(response).to have_http_status(:ok)
    end

    it "se pueden editar sin cambiar la contraseña" do
      patch user_path(legacy), params: { user: { name: "Renombrada", password: "" } }
      expect(legacy.reload.name).to eq("Renombrada")
    end

    it "al cambiar la contraseña se exige el mínimo" do
      patch user_path(legacy), params: { user: { password: "corta12", password_confirmation: "corta12" } }
      expect(legacy.reload.valid_password?("abc123")).to be(true)
    end
  end
end
