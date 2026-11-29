require "rails_helper"

RSpec.describe "Colores de la matriz según los límites de la organización", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:manager) do
    User.create!(email: "rm@test.local", password: "Faro-Demo-2026", name: "Gestora", role: :risk_manager,
                 organization: organization)
  end

  before do
    # Límites más estrictos que los de por defecto: 12 ya es Crítico
    RiskMethodologyParam.create!(organization: organization, name: "default", risk_level_thresholds: {
                                   "low" => [1, 2], "medium" => [3, 5], "high" => [6, 11], "critical" => [12, 25]
                                 })
    sign_in manager
  end

  def cell_class(path, matrix, likelihood, impact)
    get path
    Nokogiri::HTML(response.body)
            .at_css(%([data-matrix="#{matrix}"] [data-likelihood="#{likelihood}"][data-impact="#{impact}"]))["class"]
  end

  it "la página Matriz colorea con los límites de la organización" do
    expect(cell_class(risk_matrix_path, "inherent", 3, 4)).to include("bg-crit-bg")    # 12: Crítico
    expect(cell_class(risk_matrix_path, "residual", 2, 3)).to include("bg-warn-bg")    # 6: Alto
    expect(cell_class(risk_matrix_path, "residual", 1, 3)).to include("opacity-70")    # 3: Medio
    expect(cell_class(risk_matrix_path, "inherent", 1, 2)).to include("bg-good-bg")    # 2: Bajo
  end

  it "el panel colorea con los mismos límites" do
    expect(cell_class(root_path, "inherent", 3, 4)).to include("bg-crit-bg")
    expect(cell_class(root_path(matriz: "residual"), "residual", 1, 3)).to include("opacity-70")
  end
end
