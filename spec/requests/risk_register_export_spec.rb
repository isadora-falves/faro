require "rails_helper"
require "csv"
require "zip"

RSpec.describe "Exportar registro de riesgos", type: :request do
  HEADERS = [
    "Risk ID", "Asset Type", "Asset Name", "Threat", "Vulnerability", "Risk", "Risk Description", "Risk Owner",
    "Inherent Likelihood", "Inherent Impact", "Inherent Risk Score", "Inherent Risk Level", "Existing Controls",
    "Control Effectiveness", "Compliance Mapping", "Residual Likelihood", "Residual Impact", "Residual Risk Score",
    "Residual Risk Level", "Risk Treatment", "Treatment Actions", "Treatment Owner", "Deadline", "Status",
    "Validation", "Validation Evidence", "Validated By", "Last Review Date", "Next Review Date",
    # Columnas adicionales, después de las 29 del enunciado
    "Risk Category", "Identification Date", "Inherent Rationale", "Residual Rationale", "Risk Acceptance Owner",
    "Target Residual Score", "Planned Controls", "Threat Scenario"
  ].freeze

  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:cloud) { AssetType.create!(name: "Servicio cloud") }
  let(:asset) { Asset.create!(organization: organization, asset_type: cloud, name: "ArcaPedidos", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "Sin redundancia", description: "d", source: "Interno") }
  let(:threat) { Threat.create!(name: "Caída de proveedor TIC", origin: :industrial) }

  def make(role, name)
    User.create!(email: "#{name.parameterize}@test.local", password: "Faro#2026", name: name, role: role,
                 organization: organization)
  end

  let(:marta) { make(:risk_manager, "Marta Soler") }
  let(:diego) { make(:treatment_owner, "Diego Ruiz") }
  let(:ana) { make(:validator, "Ana Torres") }

  let!(:risk) do
    Risk.create!(
      organization: organization, asset: asset, risk_category: :proveedores, title: "Caída del proveedor cloud",
      threat: threat, threat_scenario: "Interrupción del proveedor cloud",
      vulnerability: vulnerability, description: "Sin pagos durante la caída", risk_owner: marta,
      inherent_likelihood: 4, inherent_impact: 5, inherent_rationale: "Dos caídas en 12 meses",
      residual_likelihood: 4, residual_impact: 3, residual_rationale: "C-12 reduce el impacto",
      risk_treatment_strategy: :mitigate, treatment_actions: "Segundo proveedor", treatment_owner: diego,
      treatment_deadline: Date.new(2026, 12, 12), acceptance_owner: marta,
      target_residual_likelihood: 3, target_residual_impact: 3, status: :validated, validation_status: :approved,
      validation_evidence: "Prueba de failover", validated_by: ana, validated_at: Time.zone.local(2026, 11, 20),
      last_review_date: Date.new(2026, 11, 20), next_review_date: Date.new(2027, 2, 20),
      created_at: Time.zone.local(2026, 10, 1, 9)
    )
  end

  let!(:other_risk) do
    Risk.create!(organization: organization, asset: asset, risk_category: :datos, title: "=HYPERLINK(\"http://x\")",
                 threat: threat, vulnerability: vulnerability, description: "@SUM(1)", risk_owner: marta,
                 inherent_likelihood: 2, inherent_impact: 2)
  end

  before do
    iso = Framework.create!(code: "ISO27001", name: "ISO")
    dora = Framework.create!(code: "DORA", name: "DORA")
    [["C-01", "Gestión de accesos", :preventive, :existing, :high, [[iso, "A.5.15"], [dora, "Art.9"]]],
     ["C-12", "Plan de continuidad", :recovery, :implemented, :medium, [[dora, "Art.11"]]],
     ["C-07", "Proveedores TIC", :directive, :planned, :medium, [[dora, "Art.28"]]]].each do |code, title, type, status, eff, reqs|
      control = UnifiedControl.create!(code: code, title: title, description: "d", control_type: type)
      reqs.each do |framework, req_code|
        requirement = FrameworkRequirement.create!(framework: framework, code: req_code, title: "t", summary: "s")
        ControlRequirementLink.create!(unified_control: control, framework_requirement: requirement)
      end
      RiskControl.create!(risk: risk, unified_control: control, status: status, effectiveness: eff)
    end
  end

  def export_csv(user, params = {})
    sign_in user
    get risks_path(params.merge(format: :csv))
    expect(response.media_type).to eq("text/csv")
    CSV.parse(response.body.delete_prefix("\uFEFF"), headers: true, col_sep: ";")
  end

  def row_for(table, code) = table.find { |row| row["Risk ID"] == code }

  describe "CSV" do
    it "tiene las 29 columnas del enunciado en orden, más las adicionales, con «;» y BOM para Excel en español" do
      sign_in marta
      get risks_path(format: :csv)
      expect(response.body).to start_with("\uFEFFRisk ID;Asset Type;Asset Name;")
      expect(response.headers["Content-Disposition"]).to match(/attachment; filename="registro-riesgos-\d{4}-\d{2}-\d{2}\.csv"/)
      expect(CSV.parse(response.body.delete_prefix("\uFEFF"), col_sep: ";").first).to eq(HEADERS)
    end

    it "rellena cada columna con nombres, etiquetas y fechas legibles" do
      row = row_for(export_csv(marta), risk.risk_code)
      expect(row.to_h).to eq(
        "Risk ID" => risk.risk_code, "Asset Type" => "Servicio cloud", "Asset Name" => "ArcaPedidos",
        "Threat" => "Caída de proveedor TIC", "Vulnerability" => "Sin redundancia", "Risk" => "Caída del proveedor cloud",
        "Risk Description" => "Sin pagos durante la caída", "Risk Owner" => "Marta Soler",
        "Inherent Likelihood" => "4", "Inherent Impact" => "5", "Inherent Risk Score" => "20",
        "Inherent Risk Level" => "Crítico",
        "Existing Controls" => "C-01 Gestión de accesos (Existente); C-12 Plan de continuidad (Implementado)",
        "Control Effectiveness" => "C-01: Alta; C-12: Media",
        "Compliance Mapping" => "DORA Art.9; DORA Art.11; DORA Art.28; ISO27001 A.5.15",
        "Residual Likelihood" => "4", "Residual Impact" => "3", "Residual Risk Score" => "12",
        "Residual Risk Level" => "Alto", "Risk Treatment" => "Mitigar", "Treatment Actions" => "Segundo proveedor",
        "Treatment Owner" => "Diego Ruiz", "Deadline" => "12/12/2026", "Status" => "Validado",
        "Validation" => "Aprobado", "Validation Evidence" => "Prueba de failover", "Validated By" => "Ana Torres",
        "Last Review Date" => "20/11/2026", "Next Review Date" => "20/02/2027",
        "Risk Category" => "Proveedores TIC", "Identification Date" => "01/10/2026",
        "Inherent Rationale" => "Dos caídas en 12 meses", "Residual Rationale" => "C-12 reduce el impacto",
        "Risk Acceptance Owner" => "Marta Soler", "Target Residual Score" => "9",
        "Planned Controls" => "C-07 Proveedores TIC (efectividad esperada: Media)",
        "Threat Scenario" => "Interrupción del proveedor cloud"
      )
    end

    it "deja vacías las celdas sin valor" do
      row = row_for(export_csv(marta), other_risk.risk_code)
      expect(row.values_at("Residual Risk Level", "Existing Controls", "Planned Controls", "Deadline", "Validated By",
                           "Threat Scenario")).to all(be_nil)
    end

    it "neutraliza el texto que Excel interpretaría como fórmula" do
      row = row_for(export_csv(marta), other_risk.risk_code)
      expect(row["Risk"]).to eq("'=HYPERLINK(\"http://x\")")
      expect(row["Risk Description"]).to eq("'@SUM(1)")
    end

    it "exporta solo los riesgos que ve quien exporta" do
      codes = export_csv(diego).map { |r| r["Risk ID"] }
      expect(codes).to eq([risk.risk_code]) # Diego solo es responsable de tratamiento de este
    end

    it "respeta los filtros de la lista" do
      codes = export_csv(marta, q: { status_eq: "validated" }).map { |r| r["Risk ID"] }
      expect(codes).to eq([risk.risk_code])
    end
  end

  describe "Excel" do
    def export_xlsx(user)
      sign_in user
      get risks_path(format: :xlsx)
      expect(response.media_type).to eq("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet")
      Zip::File.open_buffer(response.body) do |zip|
        return {
          sheet: Nokogiri::XML(zip.read("xl/worksheets/sheet1.xml")).remove_namespaces!,
          styles: Nokogiri::XML(zip.read("xl/styles.xml")).remove_namespaces!
        }
      end
    end

    let(:xlsx) { export_xlsx(marta) }

    def cell_text(cell) = cell.text
    def all_texts = xlsx[:sheet].css("c[t='inlineStr']").map(&:text)

    def row_cells(number) = xlsx[:sheet].css("row[r='#{number}'] c")

    it "tiene las mismas columnas, cabecera fijada con filtro y anchos ajustados" do
      expect(row_cells(1).map { |c| cell_text(c) }).to eq(HEADERS)
      expect(xlsx[:sheet].at_css("pane")["state"]).to eq("frozen")
      expect(xlsx[:sheet].at_css("autoFilter")["ref"]).to start_with("A1:")
      widths = xlsx[:sheet].css("cols col").map { |c| c["width"].to_f }
      expect(widths.uniq.size).to be > 1
    end

    it "guarda números como números y texto peligroso como texto, nunca como fórmula" do
      expect(xlsx[:sheet].css("f")).to be_empty
      expect(all_texts).to include("=HYPERLINK(\"http://x\")")
      score = row_cells(2).find { |c| c["r"].start_with?("K") }
      expect(score["t"]).to eq("n") # numérico
    end

    it "colorea las celdas de nivel según el nivel de riesgo" do
      fills = xlsx[:styles].css("fills fill patternFill fgColor").map { |c| c["rgb"] }
      expect(fills).to include("FFFBE1DF", "FFFCEAD1") # Crítico y Alto/Medio
      level_cells = %w[L S].map { |col| xlsx[:sheet].at_css("c[r='#{col}2']") }
      expect(level_cells.map { |c| c["s"] }.uniq.size).to eq(2) # Crítico y Alto con estilos distintos
    end
  end

  it "la lista tiene el botón «Exportar registro» con CSV y Excel, conservando los filtros" do
    sign_in marta
    get risks_path(q: { status_eq: "validated" })
    page = Nokogiri::HTML(response.body)
    expect(page.text).to include("Exportar registro")
    hrefs = page.css("a[data-turbo='false']").map { |a| a["href"] }
    expect(hrefs).to include(a_string_matching(%r{/risks\.csv\?.*status_eq%5D=validated}),
                             a_string_matching(%r{/risks\.xlsx\?.*status_eq%5D=validated}))
  end
end
