require "rails_helper"

# Prova que a restrição de acesso é efetiva (bloqueia no controller/policy),
# não apenas um filtro de interface — exigência explícita do enunciado.
RSpec.describe "Autorización entre papéis", type: :request do
  let(:organization) { Organization.create!(name: "ArcaNube de prueba") }
  let(:asset_type) { AssetType.create!(name: "Servicio cloud de prueba") }
  let(:asset) do
    Asset.create!(organization: organization, asset_type: asset_type, name: "Activo de prueba", criticality: :high)
  end

  let(:risk_manager) do
    User.create!(email: "rm@test.local", password: "Faro#2026", name: "Gestora", role: :risk_manager,
                 organization: organization)
  end
  let(:treatment_owner_a) do
    User.create!(email: "to_a@test.local", password: "Faro#2026", name: "Responsable A", role: :treatment_owner,
                 organization: organization)
  end
  let(:treatment_owner_b) do
    User.create!(email: "to_b@test.local", password: "Faro#2026", name: "Responsable B", role: :treatment_owner,
                 organization: organization)
  end
  let(:validator) do
    User.create!(email: "val@test.local", password: "Faro#2026", name: "Validadora", role: :validator,
                 organization: organization)
  end
  let(:viewer) do
    User.create!(email: "view@test.local", password: "Faro#2026", name: "Consulta", role: :viewer,
                 organization: organization)
  end

  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }
  let(:risk_of_a) do
    Risk.create!(
      organization: organization, asset: asset, risk_category: :acceso,
      title: "Riesgo de A", threat: test_threat, vulnerability: vulnerability, description: "d",
      risk_owner: treatment_owner_a, inherent_likelihood: 3, inherent_impact: 3,
      treatment_owner: treatment_owner_a
    )
  end

  describe "restrição efetiva de acesso aos riscos (não é só filtro de UI)" do
    it "um treatment_owner não consegue abrir um risco de outro responsável" do
      sign_in treatment_owner_b
      get risk_path(risk_of_a)
      # policy_scope já exclui o registro da consulta — 404, nem revela que o risco existe
      # (mais seguro do que um 403/redirect, que confirmaria a existência do registro).
      expect(response).to have_http_status(:not_found)
    end

    it "um treatment_owner consegue abrir o próprio risco" do
      sign_in treatment_owner_a
      get risk_path(risk_of_a)
      expect(response).to have_http_status(:ok)
    end

    it "o índice de riscos não lista riscos de outro treatment_owner" do
      sign_in treatment_owner_b
      get risks_path
      expect(response.body).not_to include(risk_of_a.risk_code)
    end
  end

  describe "só quem pode criar riesgos vê o botão/rota habilitados" do
    it "risk_manager pode acessar o formulário de novo riesgo" do
      sign_in risk_manager
      get new_risk_path
      expect(response).to have_http_status(:ok)
    end

    it "treatment_owner é bloqueado ao tentar acessar o formulário de novo riesgo" do
      sign_in treatment_owner_a
      get new_risk_path
      expect(response).to redirect_to(root_path)
    end
  end

  describe "a aba Validación só é editável pelo papel validator" do
    before { risk_of_a.update!(validation_status: :pending) }

    it "treatment_owner não consegue alterar validation_status mesmo enviando o parâmetro" do
      sign_in treatment_owner_a
      patch risk_path(risk_of_a, tab: "validacion"), params: { risk: { validation_status: "approved" } }
      expect(risk_of_a.reload.validation_status).to eq("pending")
    end

    it "validator consegue aprovar um risco pendente de validação" do
      sign_in validator
      patch risk_path(risk_of_a, tab: "validacion"),
            params: { risk: { validation_status: "approved", validation_evidence: "Evidencia" } }
      expect(risk_of_a.reload.validation_status).to eq("approved")
    end
  end

  describe "a tela de Usuarios é restrita ao papel admin" do
    it "bloqueia risk_manager" do
      sign_in risk_manager
      get users_path
      expect(response).to redirect_to(root_path)
    end

    it "bloqueia viewer" do
      sign_in viewer
      get users_path
      expect(response).to redirect_to(root_path)
    end
  end
end
