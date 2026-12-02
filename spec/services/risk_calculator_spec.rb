require "rails_helper"

# A regra de redução do risco residual é a pieza que el profesor advirtió
# explícitamente que "no será suficiente asignar valores de forma arbitraria".
# Estes testes documentam e travam essa regra.
RSpec.describe RiskCalculator do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo de prueba") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "Activo", criticality: :high) }
  let(:owner) do
    User.create!(email: "owner@test.local", password: "Faro#2026", name: "Dueña", role: :risk_manager,
                 organization: organization)
  end

  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }
  let(:risk) do
    Risk.create!(
      organization: organization, asset: asset, risk_category: :acceso,
      title: "Riesgo", threat: test_threat, vulnerability: vulnerability, description: "d",
      risk_owner: owner, inherent_likelihood: 4, inherent_impact: 5
    )
  end

  def build_control(code:, control_type:)
    UnifiedControl.create!(code: code, title: code, description: "d", control_type: control_type)
  end

  describe "#apply (nivel a partir de la puntuación)" do
    it "clasifica 20 (4×5) como crítico" do
      described_class.new(risk).apply
      expect(risk.inherent_risk_level).to eq("critical")
    end

    it "clasifica un score de 6 como medio" do
      risk.update_columns(inherent_likelihood: 2, inherent_impact: 3) # rubocop:disable Rails/SkipsModelValidations
      described_class.new(risk.reload).apply
      expect(risk.inherent_risk_level).to eq("medium")
    end
  end

  describe "#suggested_residual" do
    it "sin controles existentes ni implementados, no reduce nada" do
      result = described_class.new(risk).suggested_residual
      expect(result).to eq(likelihood: 4, impact: 5)
    end

    it "un control preventivo/detectivo de efectividad alta reduce la PROBABILIDAD en 2 niveles" do
      control = build_control(code: "C-X1", control_type: :preventive)
      RiskControl.create!(risk: risk, unified_control: control, status: :implemented, effectiveness: :high)

      result = described_class.new(risk).suggested_residual
      expect(result).to eq(likelihood: 2, impact: 5) # 4 - 2, impacto sin cambios
    end

    it "un control directivo reduce la PROBABILIDAD, como uno preventivo" do
      control = build_control(code: "C-XD", control_type: :directive)
      RiskControl.create!(risk: risk, unified_control: control, status: :implemented, effectiveness: :medium)

      result = described_class.new(risk).suggested_residual
      expect(result).to eq(likelihood: 3, impact: 5)
    end

    it "un control correctivo/de recuperación de efectividad media reduce el IMPACTO en 1 nivel" do
      control = build_control(code: "C-X2", control_type: :recovery)
      RiskControl.create!(risk: risk, unified_control: control, status: :implemented, effectiveness: :medium)

      result = described_class.new(risk).suggested_residual
      expect(result).to eq(likelihood: 4, impact: 4) # 5 - 1, probabilidad sin cambios
    end

    it "un control PLANIFICADO (no implementado) no reduce nada todavía" do
      control = build_control(code: "C-X3", control_type: :preventive)
      RiskControl.create!(risk: risk, unified_control: control, status: :planned, effectiveness: :high)

      result = described_class.new(risk).suggested_residual
      expect(result).to eq(likelihood: 4, impact: 5)
    end

    it "un control EXISTENTE reduce igual que uno implementado" do
      control = build_control(code: "C-X7", control_type: :preventive)
      RiskControl.create!(risk: risk, unified_control: control, status: :existing, effectiveness: :high)

      result = described_class.new(risk).suggested_residual
      expect(result).to eq(likelihood: 2, impact: 5)
    end

    it "combina controles existentes e implementados y usa la mayor efectividad" do
      existing = build_control(code: "C-X8", control_type: :detective)
      implemented = build_control(code: "C-X9", control_type: :corrective)
      RiskControl.create!(risk: risk, unified_control: existing, status: :existing, effectiveness: :medium)
      RiskControl.create!(risk: risk, unified_control: implemented, status: :implemented, effectiveness: :high)

      result = described_class.new(risk).suggested_residual
      expect(result).to eq(likelihood: 3, impact: 3) # 4 - 1 (existente), 5 - 2 (implementado)
    end

    it "usa la MAYOR efectividad entre varios controles preventivos/detectivos implementados" do
      low = build_control(code: "C-X4", control_type: :detective)
      high = build_control(code: "C-X5", control_type: :preventive)
      RiskControl.create!(risk: risk, unified_control: low, status: :implemented, effectiveness: :low)
      RiskControl.create!(risk: risk, unified_control: high, status: :implemented, effectiveness: :high)

      result = described_class.new(risk).suggested_residual
      expect(result[:likelihood]).to eq(2) # usa high (−2), no low (−0)
    end

    it "nunca reduce por debajo de 1" do
      control = build_control(code: "C-X6", control_type: :preventive)
      RiskControl.create!(risk: risk, unified_control: control, status: :implemented, effectiveness: :high)
      risk.update_columns(inherent_likelihood: 2) # rubocop:disable Rails/SkipsModelValidations

      result = described_class.new(risk.reload).suggested_residual
      expect(result[:likelihood]).to eq(1) # 2 - 2 = 0, pero el piso es 1
    end
  end
end
