require "rails_helper"

RSpec.describe "Cobertura normativa en el panel", type: :request do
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
                 inherent_likelihood: 3, inherent_impact: 3)
  end
  let(:dora) { Framework.create!(code: "DORA", name: "DORA") }

  # 4 requisitos DORA, uno cubierto por cada control con el estado indicado
  def control_covering(status, index)
    requirement = FrameworkRequirement.create!(framework: dora, code: "Art.#{index}", title: "t", summary: "s")
    control = UnifiedControl.create!(code: "C-#{index}", title: "c", description: "d", control_type: :preventive)
    ControlRequirementLink.create!(unified_control: control, framework_requirement: requirement)
    RiskControl.create!(risk: risk, unified_control: control, status: status, effectiveness: :medium) if status
  end

  def dora_coverage
    sign_in manager
    get root_path
    response.body[%r{(\d+)%</div>\s*<div[^>]*>Cobertura DORA}, 1].to_i
  end

  it "cuenta los requisitos cubiertos por controles existentes e implementados" do
    control_covering(:existing, 1)
    control_covering(:implemented, 2)
    control_covering(:planned, 3)
    control_covering(nil, 4)

    expect(dora_coverage).to eq(50)
  end
end
