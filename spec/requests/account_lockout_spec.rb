require "rails_helper"

RSpec.describe "Bloqueo por intentos fallidos", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) do
    User.create!(email: "u@test.local", password: "Faro#2026", name: "U", role: :viewer,
                 organization: Organization.create!(name: "Org"))
  end

  def log_in(password)
    post user_session_path, params: { user: { email: user.email, password: password } }
  end

  def signed_in?
    get root_path
    response.status == 200
  end

  def fail_times(count) = count.times { log_in("incorrecta") }

  it "avisa en el cuarto intento fallido de que queda uno" do
    fail_times(3)
    expect(flash[:alert]).to eq("Correo o contraseña inválidos.")
    log_in("incorrecta")
    expect(flash[:alert]).to eq("Te queda un intento antes de que tu cuenta se bloquee.")
  end

  it "bloquea al quinto intento fallido, aunque después la contraseña sea correcta" do
    fail_times(5)
    expect(user.reload.access_locked?).to be(true)

    log_in("Faro#2026")
    expect(flash[:alert]).to eq(I18n.t("devise.failure.locked"))
    expect(signed_in?).to be(false)
  end

  it "se desbloquea solo a los 15 minutos" do
    fail_times(5)

    travel 14.minutes do
      log_in("Faro#2026")
      expect(signed_in?).to be(false)
    end

    travel 15.minutes + 1.second do
      log_in("Faro#2026")
      expect(signed_in?).to be(true)
    end
  end

  it "un inicio de sesión correcto reinicia el contador" do
    fail_times(4)
    log_in("Faro#2026")
    delete destroy_user_session_path
    fail_times(4)

    expect(user.reload.access_locked?).to be(false)
  end

  it "el mensaje de bloqueo dice cuándo volver a intentarlo" do
    expect(I18n.t("devise.failure.locked")).to include("15 minutos")
  end
end
