require "rails_helper"

RSpec.describe "Permisos del responsable del riesgo y bloqueo en validación", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:other_asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "B", criticality: :low) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }
  let(:control) { UnifiedControl.create!(code: "C-01", title: "c", description: "d", control_type: :preventive) }

  def make(role, name = role.to_s)
    User.create!(email: "#{name}@test.local", password: "Faro#2026", name: name, role: role, organization: organization)
  end

  let(:manager) { make(:risk_manager) }
  let(:diego) { make(:treatment_owner, "diego") }
  let(:other_owner) { make(:treatment_owner, "otra") }

  def build_risk(owner, **attrs)
    Risk.create!({ organization: organization, asset: asset, risk_category: :datos, title: "Original", threat: test_threat,
                   vulnerability: vulnerability, description: "d", risk_owner: owner,
                   inherent_likelihood: 3, inherent_impact: 4 }.merge(attrs))
  end

  # Cambios de las pestañas 1 a 6
  TAB_CHANGES = {
    title: "Nuevo título", asset_id: :other_asset, inherent_likelihood: 2, residual_likelihood: 2, residual_impact: 3,
    residual_rationale: "C-01 reduce", risk_treatment_strategy: "mitigate", treatment_actions: "Acciones",
    treatment_deadline: "2026-12-31", treatment_owner_id: :other_owner
  }.freeze

  def tab_params
    TAB_CHANGES.transform_values { |v| v.is_a?(Symbol) ? public_send(v).id : v }
  end

  def edit(user, risk, attrs)
    sign_in user
    patch risk_path(risk, tab: "tratamiento"), params: { risk: attrs }
    risk.reload
  end

  describe "el responsable del riesgo (sin ser responsable de tratamiento)" do
    let(:risk) { build_risk(diego) }

    it "edita las pestañas 1 a 6, incluido el responsable de tratamiento" do
      edit(diego, risk, tab_params)
      expect(risk).to have_attributes(title: "Nuevo título", asset: other_asset, inherent_likelihood: 2,
                                      residual_likelihood: 2, residual_rationale: "C-01 reduce",
                                      risk_treatment_strategy: "mitigate", treatment_owner: other_owner)
    end

    it "asocia controles" do
      sign_in diego
      patch risk_controles_path(risk),
            params: { risk_controls: { control.id => { associated: "1", status: "existing", effectiveness: "high" } } }
      expect(risk.risk_controls.count).to eq(1)
    end

    it "lo envía a validación" do
      sign_in diego
      patch submit_validation_risk_path(risk)
      expect(risk.reload).to have_attributes(validation_status: "pending", status: "pending_validation")
    end

    it "usa los estados de trabajo, pero no «Validado», «Cerrado» ni «Aceptado»" do
      expect(edit(diego, risk, status: "in_treatment").status).to eq("in_treatment")
      %w[validated closed accepted].each do |status|
        expect(edit(diego, risk, status: status).status).to eq("in_treatment")
      end
    end

    it "no cambia su propio responsable ni datos de validación, y no puede eliminarlo" do
      edit(diego, risk, risk_owner_id: manager.id, validation_status: "approved", validation_evidence: "x")
      expect(risk).to have_attributes(risk_owner: diego, validation_status: "not_submitted", validation_evidence: nil)

      delete risk_path(risk)
      expect(Risk.exists?(risk.id)).to be(true)
    end

    it "ve habilitados los campos de las pestañas 1 a 6, pero no el responsable del riesgo" do
      sign_in diego
      get risk_path(risk)
      page = Nokogiri::HTML(response.body)
      %w[title asset_id threat_id inherent_likelihood residual_likelihood risk_treatment_strategy treatment_owner_id].each do |field|
        expect(page.at_css("[name='risk[#{field}]']")["disabled"]).to be_nil, field
      end
      expect(page.at_css("[name='risk[risk_owner_id]']")["disabled"]).to be_present
    end
  end

  it "un validador responsable del riesgo lo edita pero no lo valida" do
    ana = make(:validator, "ana")
    risk = build_risk(ana)
    expect(edit(ana, risk, title: "Editado por Ana").title).to eq("Editado por Ana")

    risk.update!(validation_status: :pending, status: :pending_validation)
    edit(ana, risk, validation_status: "approved", validation_evidence: "e")
    expect(risk.validation_status).to eq("pending")
  end

  it "Consulta no gana permisos aunque sea responsable del riesgo" do
    viewer = make(:viewer)
    risk = build_risk(viewer)
    expect(edit(viewer, risk, title: "No").title).to eq("Original")
  end

  it "los riesgos de otros siguen igual: el responsable de tratamiento de otro riesgo no ve ni edita este" do
    risk = build_risk(manager)
    sign_in other_owner
    patch risk_path(risk), params: { risk: { title: "No" } }
    expect(response).to have_http_status(:not_found)
    expect(risk.reload.title).to eq("Original")
  end

  describe "bloqueo mientras está «Pendiente de validación»" do
    let(:risk) { build_risk(diego, treatment_owner: other_owner, validation_status: :pending, status: :pending_validation) }
    let(:notice) { "En validación: para modificarlo, el validador debe rechazarlo" }

    { "el responsable del riesgo" => :diego, "el responsable de tratamiento" => :other_owner }.each do |label, who|
      it "#{label} no puede modificar las pestañas 1 a 6 ni los controles, y ve el aviso" do
        user = public_send(who)
        edit(user, risk, title: "No", treatment_actions: "No", status: "in_treatment")
        expect(risk).to have_attributes(title: "Original", treatment_actions: nil, status: "pending_validation")
        expect(flash[:alert]).to eq(notice)

        patch risk_controles_path(risk),
              params: { risk_controls: { control.id => { associated: "1", status: "existing", effectiveness: "high" } } }
        expect(risk.risk_controls).to be_empty
        expect(flash[:alert]).to eq(notice)

        get risk_path(risk)
        page = Nokogiri::HTML(response.body)
        expect(page.text).to include(notice)
        expect(page.at_css("[name='risk[title]']")["disabled"]).to be_present
        expect(page.at_css("[name='risk[treatment_actions]']")["disabled"]).to be_present
      end
    end

    %i[risk_manager admin].each do |role|
      it "#{role} sigue pudiendo editarlo, sin aviso" do
        user = role == :risk_manager ? manager : make(:admin)
        expect(edit(user, risk, title: "Corregido").title).to eq("Corregido")
        get risk_path(risk)
        expect(response.body).not_to include(notice)
      end
    end

    it "al rechazarlo, el responsable vuelve a poder editarlo" do
      risk.update!(validation_status: :rejected, status: :in_treatment, validation_evidence: "e")
      expect(edit(diego, risk, title: "Tras el rechazo").title).to eq("Tras el rechazo")
    end
  end
end
