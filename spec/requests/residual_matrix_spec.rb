require "rails_helper"

RSpec.describe "Matriz de riesgo residual", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }
  let(:manager) do
    User.create!(email: "rm@test.local", password: "Faro#2026", name: "Gestora", role: :risk_manager,
                 organization: organization)
  end

  def make_risk(title, residual: nil)
    likelihood, impact = residual
    Risk.create!(organization: organization, asset: asset, risk_category: :acceso, title: title, threat: test_threat,
                 vulnerability: vulnerability, description: "d", risk_owner: manager,
                 inherent_likelihood: 4, inherent_impact: 5,
                 residual_likelihood: likelihood, residual_impact: impact)
  end

  let!(:treated) { make_risk("Tratado", residual: [2, 3]) }
  let!(:pending) { make_risk("Sin residual") }

  before { sign_in manager }

  def codes_in(page, matrix, likelihood, impact)
    page.css(%([data-matrix="#{matrix}"] [data-likelihood="#{likelihood}"][data-impact="#{impact}"] a))
        .map { |a| a["title"].split(" · ").first }
  end

  describe "página Matriz" do
    let(:page) do
      get risk_matrix_path
      Nokogiri::HTML(response.body)
    end

    it "sitúa cada riesgo por su valor inherente y por su valor residual" do
      expect(codes_in(page, "inherent", 4, 5)).to contain_exactly(treated.risk_code, pending.risk_code)
      expect(codes_in(page, "residual", 2, 3)).to eq([treated.risk_code])
      expect(page.css('[data-matrix="residual"] a').size).to eq(1)
    end

    it "indica los riesgos que aún no tienen residual evaluado" do
      expect(page.at_css('[data-matrix="residual"]').text).to include("1 riesgo sin residual evaluado")
    end

    it "la lista muestra el paso de inherente a residual" do
      text = page.at_css("[data-risk-list]").text.squish
      expect(text).to include("#{treated.risk_code} Tratado Crítico → Medio", "#{pending.risk_code} Sin residual Crítico → —")
    end
  end

  describe "panel" do
    def dashboard_cell(matrix, likelihood, impact)
      get root_path(matriz: matrix)
      Nokogiri::HTML(response.body)
              .at_css(%([data-matrix="#{matrix}"] [data-likelihood="#{likelihood}"][data-impact="#{impact}"]))
    end

    it "por defecto muestra la matriz inherente" do
      get root_path
      expect(Nokogiri::HTML(response.body).at_css('[data-matrix="inherent"]')).to be_present
      expect(dashboard_cell("inherent", 4, 5).text.strip).to eq("2")
    end

    it "con el selector muestra la residual, con enlace filtrado" do
      cell = dashboard_cell("residual", 2, 3)
      expect(cell.text.strip).to eq("1")
      expect(cell["href"]).to include("residual_likelihood_eq", "residual_impact_eq")
    end

    it "el enlace de la celda residual filtra la lista de riesgos" do
      get risks_path(q: { residual_likelihood_eq: 2, residual_impact_eq: 3 })
      expect(response.body).to include(treated.risk_code)
      expect(response.body).not_to include(pending.risk_code)
    end
  end
end
