require "rails_helper"

RSpec.describe "Visibilidad de la auditoría", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }

  def make(role, name = role.to_s)
    User.create!(email: "#{name}@test.local", password: "faro1234", name: name, role: role,
                 organization: organization)
  end

  let(:manager) { make(:risk_manager) }
  let(:owner_a) { make(:treatment_owner, "a") }
  let(:owner_b) { make(:treatment_owner, "b") }

  # Riesgo con activo y control propios, todos con historial
  def build_risk(tag, owner)
    asset = Asset.create!(organization: organization, asset_type: asset_type, name: "Activo-#{tag}",
                          criticality: :high)
    risk = Risk.create!(organization: organization, asset: asset, risk_category: :acceso, title: "Titulo-#{tag}",
                        threat: "t", vulnerability: vulnerability, description: "d", risk_owner: manager,
                        treatment_owner: owner, inherent_likelihood: 3, inherent_impact: 3)
    control = UnifiedControl.create!(code: "C-#{tag}", title: "c", description: "d", control_type: :preventive)
    RiskControl.create!(risk: risk, unified_control: control, status: :planned, effectiveness: :low)
    risk
  end

  around { |example| PaperTrail.request(enabled: true) { example.run } }

  let!(:risk_a) { build_risk("A", owner_a) }
  let!(:risk_b) { build_risk("B", owner_b) }

  # Riesgos que aparecen enlazados en la página
  def codes_seen_by(user)
    sign_in user
    get audit_path
    expect(response).to have_http_status(:ok)
    [risk_a, risk_b].map(&:risk_code).select { |code| response.body.include?(code) }
  end

  # Registros cuyo historial alcanza el usuario, también controles y activos
  def records_visible_to(user)
    AuditPolicy::Scope.new(user, PaperTrail::Version).resolve.pluck(:item_type, :item_id).uniq
  end

  def records_of(risk)
    [["Risk", risk.id], ["Asset", risk.asset_id], *risk.risk_controls.map { |rc| ["RiskControl", rc.id] }]
  end

  it "el responsable de tratamiento solo ve lo de sus riesgos" do
    expect(codes_seen_by(owner_a)).to eq([risk_a.risk_code])
    expect(records_visible_to(owner_a)).to match_array(records_of(risk_a))
  end

  it "el validador solo ve los riesgos enviados a validación" do
    validator = make(:validator)
    risk_a.update!(validation_status: :pending)
    expect(codes_seen_by(validator)).to eq([risk_a.risk_code])
    expect(records_visible_to(validator)).to match_array(records_of(risk_a))
  end

  it "no muestra riesgos eliminados a quien tiene visibilidad limitada" do
    risk_b.destroy
    expect(records_visible_to(owner_b)).to be_empty
  end

  %i[admin risk_manager viewer].each do |role|
    it "#{role} ve el historial completo" do
      user = role == :risk_manager ? manager : make(role)
      expect(codes_seen_by(user)).to eq([risk_a.risk_code, risk_b.risk_code])
      expect(records_visible_to(user)).to include(*records_of(risk_a), *records_of(risk_b))
    end
  end
end
