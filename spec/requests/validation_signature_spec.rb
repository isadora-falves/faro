require "rails_helper"

RSpec.describe "Firma de la validación", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }

  def make(role)
    User.create!(email: "#{role}@test.local", password: "Faro#2026", name: role.to_s, role: role,
                 organization: organization)
  end

  let(:validator) { make(:validator) }
  let(:manager) { make(:risk_manager) }
  let(:owner) { make(:treatment_owner) }
  let(:risk) do
    Risk.create!(organization: organization, asset: asset, risk_category: :acceso, title: "R", threat: test_threat,
                 vulnerability: vulnerability, description: "d", risk_owner: manager, treatment_owner: owner,
                 inherent_likelihood: 3, inherent_impact: 3,
                 status: :pending_validation, validation_status: :pending)
  end

  def decide(user, decision, **extra)
    sign_in user
    params = { validation_status: decision, validation_evidence: "Evidencia revisada", **extra }
    patch risk_path(risk, tab: "validacion"), params: { risk: params }
    risk.reload
  end

  { "approved" => "validated", "rejected" => "in_treatment" }.each do |decision, status|
    it "al marcar #{decision} firma quien decide y el riesgo pasa a #{status}" do
      decide(validator, decision, validated_by_id: manager.id, validated_at: "2000-01-01", status: "closed")

      expect(risk).to have_attributes(validation_status: decision, status: status, validated_by: validator)
      expect(risk.validated_at).to be_within(1.minute).of(Time.current)
    end
  end

  it "guardar sin decidir no firma ni cambia el estado" do
    decide(validator, "pending", validation_evidence: "en revisión", validated_by_id: manager.id)

    expect(risk).to have_attributes(validation_evidence: "en revisión", status: "pending_validation",
                                    validated_by: nil, validated_at: nil)
  end

  it "editar un riesgo ya aprobado conserva la firma original" do
    signed_at = 3.days.ago.change(usec: 0)
    risk.update!(validation_status: :approved, status: :validated, validated_by: validator, validated_at: signed_at,
                 validation_evidence: "Evidencia original")

    decide(make(:admin), "approved", validation_evidence: "nota")

    expect(risk).to have_attributes(validated_by: validator, validated_at: signed_at, status: "validated")
  end

  it "al reenviar un riesgo rechazado se borra la firma anterior" do
    decide(validator, "rejected")
    sign_in owner
    patch submit_validation_risk_path(risk)

    expect(risk.reload).to have_attributes(validation_status: "pending", validated_by: nil, validated_at: nil)
  end

  it "el formulario no permite elegir quién firma ni cuándo" do
    sign_in validator
    get risk_path(risk, tab: "validacion")

    expect(response.body).not_to include("risk[validated_by_id]", "risk[validated_at]")
  end

  describe "evidencia obligatoria" do
    %w[approved rejected].each do |decision|
      it "no permite #{decision} sin evidencia" do
        decide(validator, decision, validation_evidence: "  ")

        expect(risk).to have_attributes(validation_status: "pending", status: "pending_validation",
                                        validated_by: nil)
        expect(flash[:alert]).to eq("La evidencia de validación es obligatoria para aprobar o rechazar.")
      end
    end
  end

  describe "fechas de revisión según el nivel residual" do
    { [5, 4] => 1, [3, 4] => 3, [2, 3] => 6, [1, 2] => 12 }.each do |(likelihood, impact), months|
      it "residual #{likelihood}x#{impact}: próxima revisión en #{months} meses" do
        risk.update!(residual_likelihood: likelihood, residual_impact: impact)
        decide(validator, "approved", last_review_date: "2000-01-01", next_review_date: "2000-01-01")

        expect(risk.last_review_date).to eq(Date.current)
        expect(risk.next_review_date).to eq(Date.current + months.months)
      end
    end

    it "sin residual evaluado usa el nivel inherente" do
      decide(validator, "rejected")
      expect(risk.next_review_date).to eq(Date.current + 6.months) # inherente 3x3 = Medio
    end

    it "también fija las fechas al rechazar" do
      risk.update!(residual_likelihood: 5, residual_impact: 4)
      decide(validator, "rejected")
      expect(risk).to have_attributes(last_review_date: Date.current, next_review_date: Date.current + 1.month)
    end

    it "guardar sin decidir no cambia las fechas (las de la evaluación inicial)" do
      dates = risk.slice(:last_review_date, :next_review_date)
      decide(validator, "pending")
      expect(risk.reload.slice(:last_review_date, :next_review_date)).to eq(dates)
    end

    it "el formulario muestra las fechas sin dejar editarlas" do
      sign_in validator
      get risk_path(risk, tab: "validacion")
      expect(response.body).to include("Próxima revisión")
      expect(response.body).not_to include("risk[last_review_date]", "risk[next_review_date]")
    end
  end

  describe "estado del riesgo para el validador" do
    it "no puede cambiar el estado a mano" do
      decide(validator, "pending", status: "validated")
      expect(risk.status).to eq("pending_validation")
    end

    it "ve el selector de estado deshabilitado" do
      sign_in validator
      get risk_path(risk)
      expect(response.body).to match(/<select[^>]*disabled[^>]*name="risk\[status\]"/)
    end
  end
end
