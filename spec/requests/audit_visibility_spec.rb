require "rails_helper"

RSpec.describe "Acceso a la auditoría", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }

  def make(role)
    User.create!(email: "#{role}@test.local", password: "Faro#2026", name: role.to_s, role: role,
                 organization: organization)
  end

  let(:owner) { make(:treatment_owner) }
  let!(:risk) do
    Risk.create!(organization: organization, asset: asset, risk_category: :acceso, title: "R", threat: test_threat,
                 vulnerability: vulnerability, description: "d", risk_owner: owner, treatment_owner: owner,
                 inherent_likelihood: 3, inherent_impact: 3, validation_status: :pending)
  end

  around { |example| PaperTrail.request(enabled: true) { example.run } }

  %i[admin risk_manager].each do |role|
    it "#{role} entra en la auditoría y ve el enlace en el menú" do
      sign_in make(role)

      get audit_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(risk.risk_code)

      get root_path
      expect(response.body).to include(%(href="#{audit_path}"))
    end
  end

  %i[treatment_owner validator viewer].each do |role|
    it "#{role} no puede entrar ni ve el enlace en el menú" do
      sign_in role == :treatment_owner ? owner : make(role)

      get audit_path
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to start_with("No tienes permiso")

      get root_path
      expect(response.body).not_to include(%(href="#{audit_path}"))
    end
  end

  it "la pestaña Historial del riesgo sigue disponible para quien puede abrirlo" do
    sign_in owner
    get risk_path(risk, tab: "historial")
    expect(response.body).to include("Historial de cambios de este riesgo", "Creación")
  end
end
