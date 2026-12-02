require "rails_helper"

RSpec.describe "Caducidad de la contraseña", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let!(:user) do
    User.create!(email: "u@test.local", password: "Faro#2026", name: "U", role: :viewer,
                 organization: Organization.create!(name: "Org"))
  end

  def log_in(password = "Faro#2026")
    post user_session_path, params: { user: { email: user.email, password: password } }
  end

  def change_password(password, confirmation = password)
    patch password_expiration_path,
          params: { user: { password: password, password_confirmation: confirmation } }
  end

  def expire! = user.update_column(:password_changed_at, 31.days.ago) # rubocop:disable Rails/SkipsModelValidations

  describe "registro de password_changed_at" do
    it "se fija al crear la cuenta" do
      expect(user.password_changed_at).to be_within(1.minute).of(Time.current)
    end

    it "se actualiza al cambiar la contraseña, y no al editar otros datos" do
      travel_to(10.days.from_now) do
        user.update!(name: "Otro nombre")
        expect(user.reload.password_changed_at).to be < 9.days.ago

        user.update!(password: "Otra#Clave1", password_confirmation: "Otra#Clave1")
        expect(user.reload.password_changed_at).to be_within(1.minute).of(Time.current)
      end
    end
  end

  describe "#password_expired?" do
    it "caduca a los 30 días del último cambio" do
      travel_to(user.password_changed_at + 29.days) { expect(user.password_expired?).to be(false) }
      travel_to(user.password_changed_at + 30.days + 1.minute) { expect(user.password_expired?).to be(true) }
    end

    it "el plazo es configurable" do
      allow(Rails.configuration.x).to receive(:password_expires_after).and_return(7.days)
      travel_to(user.password_changed_at + 8.days) { expect(user.password_expired?).to be(true) }
    end
  end

  context "con la contraseña caducada" do
    before { expire! }

    it "al entrar debe definir una nueva antes de usar el sistema" do
      log_in
      expect(response).to redirect_to(root_path)
      follow_redirect!
      expect(response).to redirect_to(edit_password_expiration_path)
      follow_redirect!
      expect(response.body).to include("Tu contraseña ha caducado")

      get risks_path
      expect(response).to redirect_to(edit_password_expiration_path)
    end

    it "puede cerrar sesión sin cambiarla" do
      log_in
      delete destroy_user_session_path
      get root_path
      expect(response).to redirect_to(new_user_session_path)
    end

    it "no acepta la misma contraseña" do
      log_in
      change_password("Faro#2026")
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("La nueva contraseña debe ser distinta de la actual")
      expect(user.reload.password_expired?).to be(true)
    end

    it "no acepta una contraseña corta ni una confirmación distinta" do
      log_in
      change_password("corta12")
      expect(response).to have_http_status(:unprocessable_entity)
      change_password("Nueva#Clave1", "otra-cosa")
      expect(response).to have_http_status(:unprocessable_entity)
      expect(user.reload.valid_password?("Faro#2026")).to be(true)
    end

    it "con una contraseña nueva sigue con la sesión abierta y ya puede usar el sistema" do
      log_in
      change_password("Nueva#Clave1")
      expect(response).to redirect_to(root_path)

      get risks_path
      expect(response).to have_http_status(:ok)
      expect(user.reload).to have_attributes(password_expired?: false)
      expect(user.valid_password?("Nueva#Clave1")).to be(true)
    end
  end

  it "con la contraseña vigente no se le pide cambiarla" do
    log_in
    get risks_path
    expect(response).to have_http_status(:ok)
    get edit_password_expiration_path
    expect(response).to redirect_to(root_path)
  end
end
