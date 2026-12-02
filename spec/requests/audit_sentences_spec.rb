require "rails_helper"

RSpec.describe "Detalle legible en Auditoría e Historial", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }
  let(:marta) do
    User.create!(email: "marta@test.local", password: "Faro#2026", name: "Marta Soler", role: :risk_manager,
                 organization: organization)
  end

  around { |example| PaperTrail.request(enabled: true) { example.run } }

  let!(:risk) do
    PaperTrail.request(whodunnit: marta.id.to_s) do
      Risk.create!(organization: organization, asset: asset, risk_category: :datos, title: "Fuga", threat: test_threat,
                   vulnerability: vulnerability, description: "d", risk_owner: marta,
                   inherent_likelihood: 2, inherent_impact: 3).tap(&:touch)
    end
  end

  before { sign_in marta }

  shared_examples "detalle legible" do
    it "muestra la frase en español, oculta los toques técnicos y mantiene el detalle técnico" do
      entries = Nokogiri::HTML(response.body).css("[data-audit-entry]")
      sentences = entries.map { |e| e.at_css("[data-audit-sentence]").text.squish }
      risk_entries = entries.select { |e| e.text.include?("creó el riesgo #{risk.risk_code}") }

      expect(risk_entries.size).to eq(1)
      expect(sentences).to include(a_string_starting_with("Marta Soler creó el riesgo #{risk.risk_code} «Fuga» (Datos)"))
      expect(sentences.grep(/actualizó el registro/)).to be_empty # el touch no aparece

      technical = risk_entries.first.at_css("details[data-audit-technical]")
      expect(technical.at_css("summary").text).to eq("Ver detalle técnico")
      expect(technical.text).to include("organization_id", "risk_owner_id")
    end
  end

  context "en Auditoría" do
    before { get audit_path }
    include_examples "detalle legible"
  end

  context "en la pestaña Historial" do
    before { get risk_path(risk, tab: "historial") }
    include_examples "detalle legible"
  end

  describe "el Historial incluye los controles del riesgo" do
    let(:control) { UnifiedControl.create!(code: "C-01", title: "c", description: "d", control_type: :preventive) }
    let(:other_risk) do
      Risk.create!(organization: organization, asset: asset, risk_category: :datos, title: "Otro", threat: test_threat,
                   vulnerability: vulnerability, description: "d", risk_owner: marta,
                   inherent_likelihood: 2, inherent_impact: 2)
    end

    def history_sentences
      get risk_path(risk, tab: "historial")
      Nokogiri::HTML(response.body).css("[data-audit-entry] [data-audit-sentence]").map { |e| e.text.squish }
    end

    it "muestra asociar y desasociar controles, también si el control ya no existe, y no los de otros riesgos" do
      PaperTrail.request(whodunnit: marta.id.to_s) do
        rc = RiskControl.create!(risk: risk, unified_control: control, status: :existing, effectiveness: :high)
        rc.destroy
        RiskControl.create!(risk: other_risk, unified_control: control, status: :planned, effectiveness: :low)
      end

      sentences = history_sentences
      expect(sentences.first(2)).to eq([
        "Marta Soler desasoció el control C-01 del riesgo #{risk.risk_code}.",
        "Marta Soler asoció el control C-01 (Existente, efectividad Alta) al riesgo #{risk.risk_code}."
      ])
      expect(sentences.join).not_to include(other_risk.risk_code)
    end
  end
end
