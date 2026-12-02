require "rails_helper"

RSpec.describe "Pestaña Evaluación residual", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }
  let(:manager) do
    User.create!(email: "rm@test.local", password: "Faro#2026", name: "Gestora", role: :risk_manager,
                 organization: organization)
  end
  let(:risk) do
    Risk.create!(organization: organization, asset: asset, risk_category: :acceso, title: "R", threat: test_threat,
                 vulnerability: vulnerability, description: "d", risk_owner: manager,
                 inherent_likelihood: 4, inherent_impact: 5)
  end

  before do
    control = UnifiedControl.create!(code: "C-R", title: "c", description: "d", control_type: :recovery)
    RiskControl.create!(risk: risk, unified_control: control, status: :implemented, effectiveness: :high)
    sign_in manager
  end

  def residual_tab
    get risk_path(risk, tab: "residual")
    Nokogiri::HTML(response.body).at_css('[data-tabs-target="panel"][data-tab-name="residual"]').text.squish
  end

  it "muestra la sugerencia aunque todavía no haya residual guardado" do
    expect(residual_tab).to include("Sugerido por los controles 4 × 3 = 12 · Alto")
  end

  it "muestra la sugerencia junto al valor confirmado y avisa si difieren" do
    risk.update!(residual_likelihood: 2, residual_impact: 4)
    text = residual_tab
    expect(text).to include("Confirmado 2 × 4 = 8 · Medio", "Sugerido por los controles 4 × 3 = 12 · Alto")
    expect(text).to include("El valor confirmado difiere de la sugerencia")
  end

  it "no avisa cuando el confirmado coincide con la sugerencia" do
    risk.update!(residual_likelihood: 4, residual_impact: 3)
    expect(residual_tab).not_to include("difiere")
  end
end
