require "csv"

# Registro de riesgos para exportar (apartado 2.1 del enunciado): las 29 columnas
# en su orden y con sus nombres, seguidas de columnas adicionales. Recibe los
# riesgos ya filtrados por los permisos y filtros de quien exporta.
class RiskRegisterExport
  # [cabecera, valor, tipo en Excel]
  COLUMNS = [
    ["Risk ID", ->(r) { r.risk_code }],
    ["Asset Type", ->(r) { r.asset.asset_type.name }],
    ["Asset Name", ->(r) { r.asset.name }],
    ["Threat", ->(r) { r.threat.name }],
    ["Vulnerability", ->(r) { r.vulnerability.select_label }],
    ["Risk", ->(r) { r.title }],
    ["Risk Description", ->(r) { r.description }],
    ["Risk Owner", ->(r) { r.risk_owner&.name }],
    ["Inherent Likelihood", ->(r) { r.inherent_likelihood }, :integer],
    ["Inherent Impact", ->(r) { r.inherent_impact }, :integer],
    ["Inherent Risk Score", ->(r) { r.inherent_risk_score }, :integer],
    ["Inherent Risk Level", ->(r) { level(r.inherent_risk_level) }, :level],
    # «Actualmente implantados»: existentes e implementados (los planificados van aparte)
    ["Existing Controls", ->(r) { in_place(r).map { |rc| "#{control_name(rc)} (#{control_status(rc)})" } }],
    ["Control Effectiveness", ->(r) { in_place(r).map { |rc| "#{rc.unified_control.code}: #{effectiveness(rc)}" } }],
    ["Compliance Mapping", ->(r) { compliance(r) }],
    ["Residual Likelihood", ->(r) { r.residual_likelihood }, :integer],
    ["Residual Impact", ->(r) { r.residual_impact }, :integer],
    ["Residual Risk Score", ->(r) { r.residual_risk_score }, :integer],
    ["Residual Risk Level", ->(r) { level(r.residual_risk_level) }, :level],
    ["Risk Treatment", ->(r) { label(RisksHelper::STRATEGY_LABELS, r.risk_treatment_strategy) }],
    ["Treatment Actions", ->(r) { r.treatment_actions }],
    ["Treatment Owner", ->(r) { r.treatment_owner&.name }],
    ["Deadline", ->(r) { r.treatment_deadline }, :date],
    ["Status", ->(r) { label(RisksHelper::STATUS_LABELS, r.status) }],
    ["Validation", ->(r) { label(RisksHelper::VALIDATION_LABELS, r.validation_status) }],
    ["Validation Evidence", ->(r) { r.validation_evidence }],
    ["Validated By", ->(r) { r.validated_by&.name }],
    ["Last Review Date", ->(r) { r.last_review_date }, :date],
    ["Next Review Date", ->(r) { r.next_review_date }, :date],
    # Adicionales
    ["Risk Category", ->(r) { label(RisksHelper::CATEGORY_LABELS, r.risk_category) }],
    ["Identification Date", ->(r) { r.created_at.to_date }, :date],
    ["Inherent Rationale", ->(r) { r.inherent_rationale }],
    ["Residual Rationale", ->(r) { r.residual_rationale }],
    ["Risk Acceptance Owner", ->(r) { r.acceptance_owner&.name }],
    ["Target Residual Score", ->(r) { r.target_residual_score }, :integer],
    ["Planned Controls", ->(r) { planned(r).map { |rc| "#{control_name(rc)} (efectividad esperada: #{effectiveness(rc)})" } }],
    ["Threat Scenario", ->(r) { r.threat_scenario }]
  ].freeze

  HEADERS = COLUMNS.map(&:first).freeze
  # Excel, LibreOffice y Google Sheets ejecutan como fórmula el texto que empieza así
  FORMULA_START = /\A[=+\-@\t\r]/
  # Fondo y texto por nivel (colores del panel)
  LEVEL_COLORS = {
    "Crítico" => %w[FBE1DF 9A2B21], "Alto" => %w[FCEAD1 8A4B00],
    "Medio" => %w[FFF6E5 8A4B00], "Bajo" => %w[E1F5E9 146C43]
  }.freeze

  def initialize(risks)
    @risks = risks.includes(:threat, :vulnerability, :risk_owner, :treatment_owner, :acceptance_owner, :validated_by,
                            asset: :asset_type,
                            risk_controls: { unified_control: { framework_requirements: :framework } })
                  .reorder(:risk_code)
  end

  def filename(extension) = "registro-riesgos-#{Date.current.iso8601}.#{extension}"

  # UTF-8 con BOM para que Excel muestre bien los acentos, y «;» como separador
  # porque Excel en español usa la coma como separador decimal
  def to_csv
    "\uFEFF" + CSV.generate(col_sep: ";") do |csv|
      csv << HEADERS
      rows.each { |values| csv << values.map { |value| csv_cell(value) } }
    end
  end

  def to_xlsx
    package = Axlsx::Package.new
    package.workbook.add_worksheet(name: "Registro de riesgos") { |sheet| fill_sheet(package.workbook.styles, sheet) }
    package.to_stream.read
  end

  private

  def rows
    @rows ||= @risks.map do |risk|
      COLUMNS.map do |_, value, _type|
        result = self.class.instance_exec(risk, &value)
        result.is_a?(Array) ? result.join("; ").presence : result
      end
    end
  end

  def csv_cell(value)
    case value
    when nil then nil
    when Date then value.strftime("%d/%m/%Y")
    when String then value.match?(FORMULA_START) ? "'#{value}" : value
    else value
    end
  end

  def fill_sheet(styles, sheet)
    header = styles.add_style(b: true, fg_color: "FFFFFF", bg_color: "2F5FFF", alignment: { vertical: :center, wrap_text: true })
    date = styles.add_style(num_fmt: 14, format_code: "dd/mm/yyyy")
    levels = LEVEL_COLORS.transform_values { |(bg, fg)| styles.add_style(bg_color: bg, fg_color: fg, b: true) }
    types = COLUMNS.map { |_, _, type| { integer: :integer, date: :date }.fetch(type, :string) }

    sheet.add_row(HEADERS, style: header, types: [:string] * HEADERS.size)
    rows.each do |values|
      row_styles = COLUMNS.each_with_index.map do |(_, _, type), i|
        { date: date, level: levels[values[i]] }[type]
      end
      # Tipos explícitos: el texto nunca se interpreta como fórmula
      sheet.add_row(values, types: types, style: row_styles, escape_formulas: true)
    end

    sheet.column_widths(*column_widths)
    sheet.sheet_view.pane do |pane|
      pane.top_left_cell = "A2"
      pane.state = :frozen
      pane.y_split = 1
    end
    sheet.auto_filter = "A1:#{Axlsx.cell_r(HEADERS.size - 1, rows.size)}"
  end

  # Ancho según el contenido más largo de la columna, con mínimo y máximo
  def column_widths
    HEADERS.each_with_index.map do |name, i|
      longest = ([name] + rows.map { |values| csv_cell(values[i]).to_s }).map(&:length).max
      (longest + 2).clamp(10, 60)
    end
  end

  class << self
    private

    def controls(risk) = risk.risk_controls.sort_by { |rc| natural_key(rc.unified_control.code) }
    def in_place(risk) = controls(risk).select { |rc| RiskControl::IN_PLACE_STATUSES.include?(rc.status) }
    def planned(risk) = controls(risk).select(&:status_planned?)
    def control_name(rc) = "#{rc.unified_control.code} #{rc.unified_control.title}"
    def control_status(rc) = RisksHelper::CONTROL_STATUS_LABELS.fetch(rc.status, rc.status)
    def effectiveness(rc) = RisksHelper::EFFECTIVENESS_LABELS.fetch(rc.effectiveness, rc.effectiveness)
    def level(value) = value && RisksHelper::LEVEL_LABELS.fetch(value, value)
    def label(labels, value) = value && labels.fetch(value, value)

    # Requisitos de los controles asociados, sin repetir, en orden natural
    def compliance(risk)
      risk.risk_controls.flat_map { |rc| rc.unified_control.framework_requirements }
          .map { |req| [req.framework.code, req.code] }.uniq
          .sort_by { |framework, code| [framework, natural_key(code)] }
          .map { |framework, code| "#{framework} #{code}" }
    end

    # «Art.9» antes que «Art.11»
    def natural_key(text) = text.to_s.scan(/\d+|\D+/).map { |part| part.match?(/\d/) ? [0, part.to_i] : [1, part] }
  end
end
