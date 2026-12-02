require "rails_helper"

RSpec.describe "Notificaciones de riesgos", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let!(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let!(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }

  def make(role, name)
    User.create!(email: "#{name}@test.local", password: "Faro#2026", name: name, role: role,
                 organization: organization)
  end

  let!(:creator) { make(:risk_manager, "creadora") }
  let!(:manager) { make(:risk_manager, "gestor") }
  let!(:owner) { make(:treatment_owner, "responsable") }
  let!(:other_owner) { make(:treatment_owner, "otra") }

  def create_risk_as(user)
    sign_in user
    post risks_path, params: { risk: {
      title: "Nuevo", asset_id: asset.id, risk_category: "acceso", risk_owner_id: owner.id, threat_id: test_threat.id,
      vulnerability_id: vulnerability.id, description: "d", inherent_likelihood: 3, inherent_impact: 3
    } }
    Risk.find_by!(title: "Nuevo")
  end

  def bell_for(user)
    sign_in user
    get risks_path
    Nokogiri::HTML(response.body).at_css('[data-controller="dropdown"]')
  end

  def badge(bell) = bell.at_css("[data-notification-badge]")&.text.to_i
  def stored_items(bell) = bell.css("[data-notification-id]")

  describe "al crear un riesgo" do
    it "notifica a responsable y gestores, con el texto y el número en la campana" do
      risk = create_risk_as(creator)

      expect(Notification.where(risk: risk).pluck(:user_id)).to contain_exactly(owner.id, manager.id)

      bell = bell_for(manager)
      expect(bell.text.squish).to include("#{risk.risk_code} — nuevo riesgo registrado")
      expect(badge(bell)).to eq(1)

      expect(bell_for(owner).text.squish).to include("#{risk.risk_code} — nuevo riesgo asignado")
      expect(badge(bell_for(creator))).to eq(0)
    end
  end

  describe "al cambiar responsables" do
    let!(:risk) { create_risk_as(creator) }

    def patch_risk(attrs)
      sign_in manager
      patch risk_path(risk, tab: "tratamiento"), params: { risk: attrs }
    end

    it "notifica al responsable de tratamiento asignado, y no al repetir la misma asignación" do
      patch_risk(treatment_owner_id: other_owner.id)
      patch_risk(treatment_owner_id: other_owner.id, treatment_actions: "acciones")

      expect(Notification.where(user: other_owner, risk: risk).pluck(:kind)).to eq(["risk_assigned"])
    end

    it "notifica al nuevo responsable del riesgo" do
      patch_risk(risk_owner_id: other_owner.id)
      expect(Notification.where(user: other_owner, risk: risk).pluck(:kind)).to eq(["risk_assigned"])
    end

    it "quien pierde el acceso deja de ver la notificación y no puede seguir el enlace" do
      patch_risk(treatment_owner_id: other_owner.id)
      notification = Notification.find_by!(user: other_owner)
      patch_risk(treatment_owner_id: owner.id)

      expect(stored_items(bell_for(other_owner))).to be_empty

      patch read_notification_path(notification)
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to eq("Ya no tienes acceso a ese riesgo.")
    end
  end

  describe "marcar como leídas" do
    let!(:risk) { create_risk_as(creator) }
    let(:notification) { Notification.find_by!(user: manager) }

    it "al abrirla la marca como vista, la mantiene en la campana y baja el número" do
      sign_in manager
      patch read_notification_path(notification)
      expect(response).to redirect_to(risk_path(risk))
      expect(notification.reload.read_at).to be_present

      bell = bell_for(manager)
      item = bell.at_css(%([data-notification-id="#{notification.id}"]))
      expect(item["data-read"]).to eq("true")
      expect(item.text).to include("Vista")
      expect(badge(bell)).to eq(0)
    end

    it "«Marcar todas como leídas» marca solo las del usuario" do
      sign_in manager
      patch read_all_notifications_path
      expect(Notification.where(user: manager).unread).to be_empty
      expect(Notification.where(user: owner).unread).to be_present
    end

    it "no se puede marcar la notificación de otra persona" do
      sign_in owner
      patch read_notification_path(notification)
      expect(response).to have_http_status(:not_found)
      expect(notification.reload.read_at).to be_nil
    end
  end
end
