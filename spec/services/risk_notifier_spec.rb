require "rails_helper"

RSpec.describe RiskNotifier do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }

  def make(role, name, active: true)
    User.create!(email: "#{name}@test.local", password: "Faro#2026", name: name, role: role,
                 organization: organization, active: active)
  end

  let(:creator) { make(:risk_manager, "creadora") }
  let!(:other_manager) { make(:risk_manager, "gestor") }
  let!(:admin) { make(:admin, "admin") }
  let!(:inactive_manager) { make(:risk_manager, "baja", active: false) }
  let!(:validator) { make(:validator, "validadora") }
  let!(:viewer) { make(:viewer, "consulta") }
  let(:owner) { make(:treatment_owner, "responsable") }

  def build_risk(risk_owner: owner, treatment_owner: nil)
    Risk.create!(organization: organization, asset: asset, risk_category: :acceso, title: "R", threat: test_threat,
                 vulnerability: vulnerability, description: "d", risk_owner: risk_owner,
                 treatment_owner: treatment_owner, inherent_likelihood: 3, inherent_impact: 3)
  end

  def received(risk) = Notification.where(risk: risk).map { |n| [n.user.name, n.kind] }

  describe ".risk_created" do
    it "avisa al responsable del riesgo y a gestores y admins activos, salvo a quien lo creó" do
      risk = build_risk
      described_class.risk_created(risk, by: creator)

      expect(received(risk)).to contain_exactly(
        ["responsable", "risk_assigned"], ["gestor", "risk_registered"], ["admin", "risk_registered"]
      )
    end

    it "un gestor que además es el responsable recibe solo «asignado»" do
      risk = build_risk(risk_owner: other_manager)
      described_class.risk_created(risk, by: creator)

      expect(received(risk)).to contain_exactly(["gestor", "risk_assigned"], ["admin", "risk_registered"])
    end

    it "quien crea un riesgo del que es responsable no se avisa a sí mismo" do
      risk = build_risk(risk_owner: creator)
      described_class.risk_created(risk, by: creator)

      expect(received(risk).map(&:first)).to contain_exactly("gestor", "admin")
    end

    it "también avisa al responsable de tratamiento si ya viene asignado" do
      risk = build_risk(treatment_owner: make(:treatment_owner, "tratamiento"))
      described_class.risk_created(risk, by: creator)

      expect(received(risk)).to include(["tratamiento", "risk_assigned"])
    end
  end

  describe ".risk_assigned" do
    it "avisa al nuevo responsable y no repite si ya tiene uno sin leer" do
      risk = build_risk
      2.times { described_class.risk_assigned(risk, owner, by: creator) }
      expect(received(risk)).to eq([["responsable", "risk_assigned"]])
    end

    it "no avisa a quien se asigna a sí mismo ni a usuarios inactivos" do
      risk = build_risk
      described_class.risk_assigned(risk, creator, by: creator)
      described_class.risk_assigned(risk, inactive_manager, by: creator)
      expect(received(risk)).to be_empty
    end
  end

  it "nadie recibe aviso de un riesgo que no puede abrir" do
    risk = build_risk
    allow_any_instance_of(RiskPolicy).to receive(:show?).and_return(false) # rubocop:disable RSpec/AnyInstance
    described_class.risk_created(risk, by: creator)
    expect(received(risk)).to be_empty
  end
end
