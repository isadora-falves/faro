require "rails_helper"

RSpec.describe "Gráfico por categoría del panel", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }
  let(:manager) do
    User.create!(email: "rm@test.local", password: "Faro#2026", name: "Gestora", role: :risk_manager,
                 organization: organization)
  end

  def make_risk(category, inherent, residual = nil)
    Risk.create!(organization: organization, asset: asset, risk_category: category, title: "R#{rand(1e6)}",
                 threat: test_threat, vulnerability: vulnerability, description: "d", risk_owner: manager,
                 inherent_likelihood: inherent[0], inherent_impact: inherent[1],
                 residual_likelihood: residual&.first, residual_impact: residual&.last)
  end

  before do
    make_risk(:acceso, [4, 5], [2, 3])  # 20 → 6
    make_risk(:acceso, [3, 3], [1, 3])  # 9 → 3
    make_risk(:datos, [3, 4])           # 12, sin residual: cuenta 12 en residual
    make_risk(:datos, [2, 2], [1, 2])   # 4 → 2
    sign_in manager
    get root_path
  end

  let(:page) { Nokogiri::HTML(response.body) }
  let(:data) { JSON.parse(page.at_css("#category-chart-data").text) }

  it "solo incluye categorías con riesgos, con su número de riesgos" do
    expect(data["categories"].map { |c| [c["label"], c["count"]] }).to eq([["Acceso", 2], ["Datos", 2]])
  end

  it "usa el peor caso; sin residual confirmado cuenta el inherente" do
    acceso, datos = data["categories"]
    expect(acceso).to include("inherent" => 20, "residual" => 6, "without_residual" => 0)
    expect(datos).to include("inherent" => 12, "residual" => 12, "without_residual" => 1)
  end

  it "avisa de cuántos riesgos no tienen residual y de las categorías sin riesgos" do
    text = page.at_css("[data-category-chart]").text.squish
    expect(text).to include("1 riesgo sin residual confirmado se cuenta con su valor inherente")
    expect(text).to include("Sin riesgos: Proveedores TIC, Continuidad, Resiliencia")
  end

  it "ofrece la misma información en una tabla" do
    rows = page.css("[data-category-chart] table tbody tr").map { |tr| tr.css("td").map { |td| td.text.squish } }
    expect(rows).to eq([%w[Acceso 2 20 6 0], %w[Datos 2 12 12 1]])
  end

  it "ya no usa el radar" do
    expect(response.body).not_to include("radar")
  end
end
