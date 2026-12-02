require "rails_helper"

RSpec.describe AuditDescription do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Servicio cloud") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "ArcaPedidos", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "Sin redundancia", description: "d", source: "Interno") }

  def make(role, name)
    User.create!(email: "#{name.parameterize}@test.local", password: "Faro#2026", name: name, role: role,
                 organization: organization)
  end

  let(:marta) { make(:risk_manager, "Marta Soler") }
  let(:diego) { make(:treatment_owner, "Diego Ruiz") }
  let(:ana) { make(:validator, "Ana Torres") }

  around { |example| PaperTrail.request(enabled: true) { example.run } }

  def as(user, &) = PaperTrail.request(whodunnit: user.id.to_s, &)

  let!(:risk) do
    as(marta) do
      Risk.create!(organization: organization, asset: asset, risk_category: :proveedores, title: "Bicho papão chegando",
                   threat: test_threat, vulnerability: vulnerability, description: "d", risk_owner: diego,
                   inherent_likelihood: 3, inherent_impact: 4)
    end
  end

  def audit_sentence(description) = ApplicationController.helpers.audit_sentence(description)

  # Texto que ve la persona (sin el HTML de «ver más»)
  def sentence(version) = Nokogiri::HTML.fragment(audit_sentence(described_class.new(version))).text.squish
  def last_sentence(record = risk) = sentence(record.versions.reorder(:id).last)

  it "describe la creación del riesgo con categoría, nivel inherente y responsable" do
    expect(last_sentence).to eq(
      "Marta Soler creó el riesgo #{risk.risk_code} «Bicho papão chegando» (Proveedores TIC), " \
      "con nivel inherente Alto (3×4 = 12) y responsable Diego Ruiz."
    )
  end

  it "describe la definición del tratamiento con nombres y fechas en español" do
    as(marta) { risk.update!(risk_treatment_strategy: :mitigate, treatment_owner: diego, treatment_deadline: Date.new(2026, 12, 1)) }
    expect(last_sentence).to eq(
      "Marta Soler definió el tratamiento: estrategia Mitigar, responsable Diego Ruiz, fecha límite 01/12/2026."
    )
  end

  it "los campos vacíos que envía el formulario no aparecen como cambios" do
    as(marta) { risk.update!(risk_treatment_strategy: :mitigate, treatment_actions: "", inherent_rationale: " ") }
    expect(last_sentence).to eq("Marta Soler definió el tratamiento: estrategia Mitigar.")
  end

  it "una segunda edición del tratamiento lo «actualiza»" do
    as(marta) { risk.update!(risk_treatment_strategy: :mitigate) }
    as(marta) { risk.update!(risk_treatment_strategy: :transfer) }
    expect(last_sentence).to eq("Marta Soler actualizó el tratamiento: estrategia Transferir.")
  end

  it "describe cambios simples con el valor anterior y el nuevo" do
    as(marta) { risk.update!(title: "Caída del proveedor", status: :closed) }
    expect(last_sentence).to eq(
      "Marta Soler cambió el título de «Bicho papão chegando» a «Caída del proveedor»; " \
      "cambió el estado de Identificado a Cerrado."
    )
  end

  it "describe la reevaluación inherente y la confirmación del residual con nivel y puntuación" do
    as(marta) { risk.update!(inherent_likelihood: 4, residual_likelihood: 2, residual_impact: 3) }
    expect(last_sentence).to eq(
      "Marta Soler reevaluó el riesgo inherente de Alto (3×4 = 12) a Crítico (4×4 = 16); " \
      "confirmó el riesgo residual: Medio (2×3 = 6); " \
      "fijó la próxima revisión para el #{(Date.current + 6.months).strftime('%d/%m/%Y')}."
    )
  end

  it "describe la aprobación con la evidencia y la próxima revisión, sin repetir lo que pone el servidor" do
    risk.update!(status: :pending_validation, validation_status: :pending)
    travel_to(Time.zone.local(2026, 11, 30, 10)) do
      as(ana) do
        risk.assign_attributes(validation_status: :approved, validation_evidence: "Prueba de failover del 18/11")
        risk.apply_validation_decision(ana)
        risk.save!
      end
    end
    expect(last_sentence).to eq(
      "Ana Torres aprobó la validación con evidencia: «Prueba de failover del 18/11»; próxima revisión 28/02/2027."
    )
  end

  it "envío a validación" do
    as(diego) { risk.update!(validation_status: :pending, status: :pending_validation) }
    expect(last_sentence).to eq("Diego Ruiz envió el riesgo a validación.")
  end

  describe "controles del riesgo" do
    let(:control) { UnifiedControl.create!(code: "C-01", title: "c", description: "d", control_type: :preventive) }
    let!(:risk_control) do
      as(marta) { RiskControl.create!(risk: risk, unified_control: control, status: :existing, effectiveness: :high) }
    end

    it "asociar" do
      expect(last_sentence(risk_control)).to eq(
        "Marta Soler asoció el control C-01 (Existente, efectividad Alta) al riesgo #{risk.risk_code}."
      )
    end

    it "cambiar" do
      as(marta) { risk_control.update!(status: :implemented) }
      expect(last_sentence(risk_control)).to eq(
        "Marta Soler cambió el control C-01 del riesgo #{risk.risk_code}: estado Existente → Implementado."
      )
    end

    it "desasociar (los enums de un registro borrado vienen como números)" do
      as(marta) { risk_control.destroy }
      version = PaperTrail::Version.where(item_type: "RiskControl").reorder(:id).last
      expect(sentence(version)).to eq("Marta Soler desasoció el control C-01 del riesgo #{risk.risk_code}.")
    end
  end

  it "eliminar el riesgo" do
    code = risk.risk_code
    as(marta) { risk.destroy }
    version = PaperTrail::Version.where(item_type: "Risk", event: "destroy").last
    expect(sentence(version)).to eq("Marta Soler eliminó el riesgo #{code} «Bicho papão chegando».")
  end

  it "no muestra campos técnicos ni identificadores" do
    text = last_sentence
    %w[_id organization created_at updated_at score risk_level nil].each { |word| expect(text).not_to include(word) }
  end

  it "los textos largos muestran el inicio y «ver más» con el texto completo" do
    long = "Una caída prolongada del proveedor cloud impide procesar pagos de los 4.000 comercios durante horas enteras."
    as(marta) { risk.update!(description: long) }
    html = audit_sentence(described_class.new(risk.versions.reorder(:id).last))
    fragment = Nokogiri::HTML.fragment(html)

    expect(fragment.at_css("details summary").text).to eq("ver más")
    expect(fragment.at_css("details").text).to include(long)
    expect(fragment.children.first.text).to start_with("Marta Soler cambió la descripción: «Una caída prolongada")
    expect(fragment.children.first.text).not_to include("horas enteras")
  end

  it "escapa el contenido escrito por usuarios" do
    as(marta) { risk.update!(title: "<script>alert(1)</script>") }
    html = audit_sentence(described_class.new(risk.versions.reorder(:id).last))
    expect(html).not_to include("<script>")
    expect(html).to include("&lt;script&gt;")
  end

  it "una versión que solo toca updated_at es técnica y se oculta" do
    risk.touch
    expect(described_class.new(risk.versions.reorder(:id).last)).to be_technical_only
  end

  it "las acciones de db:seed aparecen como «Carga inicial de datos»" do
    PaperTrail.request(whodunnit: AuditDescription::SEED_WHODUNNIT) { risk.update!(title: "Otro") }
    expect(last_sentence).to start_with("Carga inicial de datos cambió el título")
  end

  it "sin usuario conocido, el autor es «Sistema»" do
    risk.update!(title: "Otro")
    expect(last_sentence).to start_with("Sistema cambió el título")
  end
end
