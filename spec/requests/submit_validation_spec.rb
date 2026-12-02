require "rails_helper"

RSpec.describe "Enviar a validación", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }

  def make(role, email = "#{role}@test.local")
    User.create!(email: email, password: "Faro#2026", name: email, role: role, organization: organization)
  end

  let(:manager) { make(:risk_manager) }
  let(:owner) { make(:treatment_owner) }
  let(:risk) do
    Risk.create!(organization: organization, asset: asset, risk_category: :acceso, title: "R", threat: test_threat,
                 vulnerability: vulnerability, description: "d", risk_owner: manager, treatment_owner: owner,
                 inherent_likelihood: 3, inherent_impact: 3)
  end

  def submit(user)
    sign_in user
    patch submit_validation_risk_path(risk)
    risk.reload
  end

  %i[treatment_owner risk_manager admin].each do |role|
    it "permite enviar a #{role}" do
      user = { treatment_owner: owner, risk_manager: manager }[role] || make(role)
      expect(submit(user)).to have_attributes(validation_status: "pending", status: "pending_validation",
                                              updated_by: user)
    end
  end

  it "permite reenviar un riesgo rechazado" do
    risk.update!(validation_status: :rejected, validation_evidence: "e")
    expect(submit(owner).validation_status).to eq("pending")
  end

  it "no permite reenviar un riesgo ya aprobado" do
    risk.update!(validation_status: :approved, status: :validated, validation_evidence: "e")
    expect(submit(owner)).to have_attributes(validation_status: "approved", status: "validated")
  end

  it "no permite enviar a consulta" do
    expect(submit(make(:viewer)).validation_status).to eq("not_submitted")
  end

  it "no permite enviar a un validador que no es responsable del riesgo" do
    risk.update!(validation_status: :rejected, validation_evidence: "e") # visible para el validador
    expect(submit(make(:validator)).validation_status).to eq("rejected")
  end

  it "permite enviar a un validador que es el responsable del riesgo" do
    risk.update!(risk_owner: make(:validator))
    expect(submit(risk.risk_owner).validation_status).to eq("pending")
  end

  it "otro responsable de tratamiento no encuentra el riesgo" do
    sign_in make(:treatment_owner, "otro@test.local")
    patch submit_validation_risk_path(risk)
    expect(response).to have_http_status(:not_found)
    expect(risk.reload.validation_status).to eq("not_submitted")
  end

  it "muestra el botón solo mientras se puede enviar" do
    sign_in owner
    get risk_path(risk, tab: "validacion")
    expect(response.body).to include(submit_validation_risk_path(risk))

    risk.update!(validation_status: :pending)
    get risk_path(risk, tab: "validacion")
    expect(response.body).not_to include(submit_validation_risk_path(risk))
  end
end
