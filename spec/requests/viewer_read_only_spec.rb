require "rails_helper"

RSpec.describe "Consulta: ficha del riesgo en solo lectura", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }
  let(:control) { UnifiedControl.create!(code: "C1", title: "c", description: "d", control_type: :preventive) }

  def make(role)
    User.create!(email: "#{role}@test.local", password: "Faro#2026", name: role.to_s, role: role,
                 organization: organization)
  end

  let(:risk) do
    Risk.create!(organization: organization, asset: asset, risk_category: :acceso, title: "Original", threat: test_threat,
                 vulnerability: vulnerability, description: "d", risk_owner: make(:risk_manager),
                 inherent_likelihood: 3, inherent_impact: 3)
  end

  before { sign_in make(:viewer) }

  it "puede abrir la ficha, incluido el Historial" do
    get risk_path(risk, tab: "historial")
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(risk.risk_code, "Historial de cambios de este riesgo")
  end

  it "ve todos los campos deshabilitados y ningún botón de guardar o enviar" do
    control
    get risk_path(risk)
    page = Nokogiri::HTML(response.body)
    fields = page.css("main input:not([type=hidden]), main select, main textarea")

    expect(fields).not_to be_empty
    expect(fields.reject { |f| f["disabled"] }.map { |f| f["name"] }).to be_empty
    expect(page.css("main input[type=submit]")).to be_empty
    expect(response.body).not_to include(submit_validation_risk_path(risk))
  end

  it "no puede modificar, enviar a validación ni eliminar" do
    patch risk_path(risk), params: { risk: { title: "Cambiado", status: "closed" } }
    patch risk_controles_path(risk),
          params: { risk_controls: { control.id => { associated: "1", status: "implemented", effectiveness: "high" } } }
    patch submit_validation_risk_path(risk)
    delete risk_path(risk)

    expect(risk.reload).to have_attributes(title: "Original", status: "identified",
                                           validation_status: "not_submitted")
    expect(risk.risk_controls).to be_empty
  end
end
