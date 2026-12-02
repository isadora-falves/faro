require "rails_helper"

RSpec.describe "Edición del propio usuario", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:admin) { make("admin@test.local", :admin) }

  def make(email, role, **attrs)
    User.create!(email: email, password: "Faro#2026", name: email, role: role,
                 organization: organization, **attrs)
  end

  before { sign_in admin }

  it "no puede desactivarse ni cambiar su rol, pero sí editar su nombre" do
    patch user_path(admin), params: { user: { name: "Nuevo", role: "viewer", active: "0" } }
    expect(admin.reload).to have_attributes(name: "Nuevo", role: "admin", active: true)
  end

  it "no puede desactivarse con la acción Desactivar" do
    delete user_path(admin)
    expect(admin.reload.active).to be(true)
  end

  it "muestra el rol propio deshabilitado y sin la casilla Activo" do
    get edit_user_path(admin)
    expect(response.body).to match(/<select[^>]*disabled[^>]*name="user\[role\]"/)
    expect(response.body).not_to include('name="user[active]"')
  end

  it "muestra la casilla Activo al editar a otro usuario" do
    get edit_user_path(make("otro@test.local", :viewer))
    expect(response.body).to include('name="user[active]"')
    expect(response.body).not_to match(/<select[^>]*disabled/)
  end

  it "no muestra la casilla Activo al crear un usuario" do
    get new_user_path
    expect(response.body).not_to include('name="user[active]"')
  end

  it "sigue pudiendo cambiar el rol y desactivar a otro usuario" do
    other = make("otro@test.local", :viewer)
    patch user_path(other), params: { user: { role: "validator", active: "0" } }
    expect(other.reload).to have_attributes(role: "validator", active: false)
  end

  it "puede reactivar a otro usuario" do
    other = make("otro@test.local", :viewer, active: false)
    patch user_path(other), params: { user: { active: "1" } }
    expect(other.reload.active).to be(true)
  end
end
