require "rails_helper"

RSpec.describe "Segregación de funciones en la validación", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }

  def make(role, name = role.to_s)
    User.create!(email: "#{name}@test.local", password: "Faro#2026", name: name, role: role,
                 organization: organization)
  end

  let(:validator) { make(:validator) }
  let(:other_validator) { make(:validator, "otra") }
  let(:manager) { make(:risk_manager) }

  def pending_risk(risk_owner: manager, treatment_owner: nil)
    Risk.create!(organization: organization, asset: asset, risk_category: :acceso, title: "R#{rand(1e6)}",
                 threat: test_threat, vulnerability: vulnerability, description: "d", risk_owner: risk_owner,
                 treatment_owner: treatment_owner, inherent_likelihood: 3, inherent_impact: 3,
                 status: :pending_validation, validation_status: :pending)
  end

  def approve(user, risk)
    sign_in user
    patch risk_path(risk, tab: "validacion"),
          params: { risk: { validation_status: "approved", validation_evidence: "e", residual_likelihood: 1 } }
    risk.reload
  end

  { "responsable del riesgo" => :risk_owner, "responsable del tratamiento" => :treatment_owner }.each do |label, field|
    it "el validador no puede aprobar un riesgo del que es #{label}" do
      risk = pending_risk(field => validator)
      expect(approve(validator, risk)).to have_attributes(validation_status: "pending", residual_likelihood: nil)
    end

    it "otro validador sí puede aprobar un riesgo cuyo #{label} es un validador" do
      risk = pending_risk(field => validator)
      expect(approve(other_validator, risk).validation_status).to eq("approved")
    end
  end

  it "tampoco el admin aprueba un riesgo del que es responsable" do
    admin = make(:admin)
    expect(approve(admin, pending_risk(risk_owner: admin)).validation_status).to eq("pending")
  end

  it "el admin sí aprueba riesgos de otros" do
    expect(approve(make(:admin), pending_risk).validation_status).to eq("approved")
  end

  it "la pestaña explica por qué no puede validar" do
    risk = pending_risk(risk_owner: validator)
    sign_in validator
    get risk_path(risk, tab: "validacion")
    expect(response.body).to include("segregación de funciones")
    expect(response.body).not_to include("Guardar validación")
  end

  it "sus propios riesgos no le aparecen como pendientes de validar" do
    own = pending_risk(treatment_owner: validator)
    other = pending_risk
    sign_in validator

    get root_path
    expect(response.body).to include(other.risk_code)
    expect(response.body).not_to include(own.risk_code)
    expect(Risk.notifications_for(validator).map { |i| i[:risk] }).to eq([other])
  end
end
