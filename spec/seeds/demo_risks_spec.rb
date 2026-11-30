require "rails_helper"
require "csv"

# Los riesgos de demostración deben respetar la regla de RiskCalculator:
# el residual confirmado coincide con el sugerido por sus controles.
RSpec.describe "Riesgos de demostración (db/seeds.rb)" do
  # Dentro de la transacción de cada ejemplo: no deja datos en la base de test
  before do
    original, $stdout = $stdout, StringIO.new
    load Rails.root.join("db/seeds.rb").to_s
  ensure
    $stdout = original
  end

  it "todo residual guardado coincide con la sugerencia de sus controles" do
    with_residual = Risk.where.not(residual_likelihood: nil)
    expect(with_residual).not_to be_empty

    with_residual.each do |risk|
      suggested = RiskCalculator.new(risk).suggested_residual
      expect([risk.residual_likelihood, risk.residual_impact])
        .to eq(suggested.values_at(:likelihood, :impact)), "#{risk.title}: #{risk.residual_rationale}"
    end
  end

  it "R1: el plan de recuperación (C-12) reduce el impacto, no la probabilidad" do
    risk = Risk.find_by!(title: "Caída del proveedor cloud de pagos")
    expect(risk).to have_attributes(residual_likelihood: 4, residual_impact: 3)
  end

  it "la inyección SQL cuenta la restricción de red como control existente, no en el inherente" do
    risk = Risk.find_by!(title: "Inyección SQL en el módulo de autenticación de la base de datos")
    control = risk.risk_controls.joins(:unified_control).find_by!(unified_controls: { code: "C-01" })

    expect(risk).to have_attributes(inherent_likelihood: 3, inherent_impact: 4)
    expect(control).to have_attributes(status: "existing", effectiveness: "medium")
    expect(RiskCalculator.new(risk).suggested_residual).to eq(likelihood: 2, impact: 4)
  end

  it "todo objetivo es alcanzable por la regla al implementar los controles planificados" do
    with_target = Risk.where.not(target_residual_likelihood: nil)
    expect(with_target).not_to be_empty

    RiskControl.status_planned.update_all(status: RiskControl.statuses[:implemented])
    with_target.each do |risk|
      reachable = RiskCalculator.new(risk).suggested_residual
      expect([risk.target_residual_likelihood, risk.target_residual_impact])
        .to eq(reachable.values_at(:likelihood, :impact)), "#{risk.title}: #{risk.treatment_actions}"
    end
  end

  it "cada riesgo tiene una amenaza del catálogo y conserva su escenario" do
    expected = {
      "Caída del proveedor cloud de pagos" => "Caída de proveedor TIC",
      "Phishing dirigido a soporte" => "Phishing e ingeniería social",
      "Fallo no detectado en copia de seguridad" => "Pérdida o corrupción de información"
    }
    expected.each do |title, threat|
      risk = Risk.find_by!(title: title)
      expect(risk.threat.name).to eq(threat)
      expect(risk.threat_scenario).to be_present
    end
    expect(Risk.joins(:threat).where(threats: { name: "Otra (revisar)" })).to be_empty
  end

  describe "ciclo de vida de los riesgos de demostración" do
    STAGE_ORDER = Risk.statuses.keys
    def at_or_after?(risk, stage) = STAGE_ORDER.index(risk.status) >= STAGE_ORDER.index(stage)

    it "hay al menos un riesgo en cada etapa de la demo" do
      expect(Risk.pluck(:status)).to include("identified", "in_treatment", "pending_validation", "validated")
    end

    it "todo riesgo después de «Identificado» tiene el residual confirmado y justificado" do
      Risk.where.not(status: :identified).find_each do |risk|
        expect([risk.residual_likelihood, risk.residual_impact, risk.residual_rationale]).to all(be_present), risk.title
      end
    end

    it "los riesgos en tratamiento o después tienen estrategia, acciones, responsable y plazo" do
      Risk.all.select { |risk| at_or_after?(risk, "in_treatment") }.each do |risk|
        expect([risk.risk_treatment_strategy, risk.treatment_actions, risk.treatment_owner, risk.treatment_deadline])
          .to all(be_present), risk.title
      end
    end

    it "la próxima revisión sigue la metodología: nivel residual o, si no hay, inherente" do
      Risk.find_each do |risk|
        level = risk.residual_risk_level || risk.inherent_risk_level
        expect(risk.next_review_date).to eq(risk.last_review_date + Risk::REVIEW_INTERVALS.fetch(level)), risk.title
      end
    end

    it "al volver a sembrar una base ya poblada, también corrige fechas de revisión antiguas" do
      phishing = Risk.find_by!(title: "Phishing dirigido a soporte")
      phishing.update_columns(last_review_date: Date.current, next_review_date: 2.days.from_now.to_date) # rubocop:disable Rails/SkipsModelValidations
      original, $stdout = $stdout, StringIO.new
      load Rails.root.join("db/seeds.rb").to_s
      $stdout = original

      expect(phishing.reload.next_review_date).to eq(Date.current + 6.months) # inherente 3×3 = Medio
    end

    it "en la exportación, los riesgos en tratamiento o después no dejan vacías las columnas de su etapa" do
      columns = ["Residual Risk Level", "Risk Treatment", "Treatment Actions", "Treatment Owner", "Deadline",
                 "Last Review Date", "Next Review Date"]
      csv = CSV.parse(RiskRegisterExport.new(Risk.all).to_csv.delete_prefix("\uFEFF"), headers: true, col_sep: ";")
      Risk.all.select { |risk| at_or_after?(risk, "in_treatment") }.each do |risk|
        row = csv.find { |r| r["Risk ID"] == risk.risk_code }
        expect(row.values_at(*columns)).to all(be_present), risk.title
      end
    end
  end
end
