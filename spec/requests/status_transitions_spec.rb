require "rails_helper"

RSpec.describe "Cambios de estado del riesgo", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }

  def make(role)
    User.create!(email: "#{role}@test.local", password: "Faro#2026", name: role.to_s, role: role,
                 organization: organization)
  end

  let(:manager) { make(:risk_manager) }
  let(:owner) { make(:treatment_owner) }
  let(:risk) do
    Risk.create!(organization: organization, asset: asset, risk_category: :acceso, title: "R", threat: test_threat,
                 vulnerability: vulnerability, description: "d", risk_owner: manager, treatment_owner: owner,
                 inherent_likelihood: 3, inherent_impact: 3, status: :in_treatment)
  end

  def change_status(user, status, **extra)
    sign_in user
    patch risk_path(risk), params: { risk: { status: status, **extra } }
    risk.reload
  end

  it "el responsable de tratamiento avanza entre estados de trabajo" do
    expect(change_status(owner, "treatment_planned").status).to eq("treatment_planned")
  end

  %w[pending_validation validated closed accepted].each do |status|
    it "el responsable de tratamiento no puede poner #{status}" do
      expect(change_status(owner, status, treatment_actions: "x"))
        .to have_attributes(status: "in_treatment", treatment_actions: nil)
      expect(flash[:alert]).to eq("No puedes cambiar el riesgo a ese estado.")
    end

    it "el responsable de tratamiento no puede sacar un riesgo de #{status}" do
      risk.update!(status: status)
      expect(change_status(owner, "in_treatment").status).to eq(status)
    end
  end

  %w[closed accepted treatment_planned].each do |status|
    it "el gestor de riesgos sigue pudiendo poner #{status}" do
      expect(change_status(manager, status).status).to eq(status)
    end
  end

  describe "«Validado» solo llega por la decisión de validación" do
    %i[risk_manager admin].each do |role|
      it "#{role} no puede poner validated a mano" do
        user = role == :risk_manager ? manager : make(role)
        expect(change_status(user, "validated")).to have_attributes(status: "in_treatment", validated_by: nil)
        expect(flash[:alert]).to eq("No puedes cambiar el riesgo a ese estado.")
      end

      it "#{role} no ve «Validado» en el selector" do
        sign_in role == :risk_manager ? manager : make(role)
        get risk_path(risk)
        expect(response.body).to include('value="closed"', 'value="accepted"')
        expect(response.body).not_to include('value="validated"')
      end
    end

    it "un riesgo ya validado muestra su estado y se puede cerrar" do
      risk.update!(status: :validated)
      sign_in manager
      get risk_path(risk)
      expect(response.body).to match(/<option selected="selected" value="validated">/)
      expect(change_status(manager, "closed").status).to eq("closed")
    end
  end

  it "el selector solo ofrece al responsable los estados de trabajo" do
    sign_in owner
    get risk_path(risk)
    expect(response.body).to include('value="treatment_planned"')
    expect(response.body).not_to include('value="validated"')
  end

  it "el selector aparece deshabilitado cuando el estado está bloqueado" do
    risk.update!(status: :validated)
    sign_in owner
    get risk_path(risk)
    expect(response.body).to match(/<select[^>]*disabled[^>]*name="risk\[status\]"/)
  end
end
