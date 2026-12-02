require "rails_helper"

# Un valor de enum que no existe no debe provocar un error 500
RSpec.describe "Valores de enum inválidos", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }

  def make(role)
    User.create!(email: "#{role}@test.local", password: "Faro#2026", name: role.to_s, role: role,
                 organization: organization)
  end

  let(:manager) { make(:risk_manager) }
  let(:risk) do
    Risk.create!(organization: organization, asset: asset, risk_category: :acceso, title: "R", threat: test_threat,
                 vulnerability: vulnerability, description: "d", risk_owner: manager,
                 inherent_likelihood: 3, inherent_impact: 3, risk_treatment_strategy: :mitigate)
  end

  def patch_risk(user, attrs)
    sign_in user
    patch risk_path(risk), params: { risk: attrs }
    expect(response).to redirect_to(risk_path(risk))
    risk.reload
  end

  { risk_category: "Categoría", risk_treatment_strategy: "Estrategia de tratamiento" }.each do |field, label|
    it "#{field}: rechaza el valor con un aviso en lugar de un error 500" do
      expect(patch_risk(manager, field => "inventado").public_send(field)).not_to eq("inventado")
      expect(flash[:alert]).to eq("#{label} no es un valor válido")
    end
  end

  it "status: rechaza el valor con un aviso" do
    expect(patch_risk(manager, status: "inventado").status).to eq("identified")
    expect(flash[:alert]).to be_present
  end

  it "validation_status: el validador recibe un aviso" do
    risk.update!(status: :pending_validation, validation_status: :pending)
    expect(patch_risk(make(:validator), validation_status: "inventado").validation_status).to eq("pending")
    expect(flash[:alert]).to eq("Estado de validación no es un valor válido")
  end

  it "la estrategia puede quedar vacía" do
    expect(patch_risk(manager, risk_treatment_strategy: "").risk_treatment_strategy).to be_nil
  end

  it "controles: un estado o efectividad inválidos no se guardan y se avisa" do
    control = UnifiedControl.create!(code: "C-1", title: "c", description: "d", control_type: :preventive)
    sign_in manager
    patch risk_controles_path(risk),
          params: { risk_controls: { control.id => { associated: "1", status: "inventado", effectiveness: "high" } } }

    expect(risk.risk_controls).to be_empty
    expect(flash[:alert]).to eq("No se pudo guardar el control C-1: Estado no es un valor válido")
  end

  it "usuarios: un rol inválido devuelve el formulario con el error" do
    sign_in make(:admin)
    post users_path, params: { user: { name: "N", email: "n@test.local", role: "superadmin",
                                       password: "Faro#2026", password_confirmation: "Faro#2026" } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Rol no es un valor válido")
    expect(User.find_by(email: "n@test.local")).to be_nil
  end
end
