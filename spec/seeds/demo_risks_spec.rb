require "rails_helper"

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
end
