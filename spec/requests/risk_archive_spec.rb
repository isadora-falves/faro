require "rails_helper"
require "csv"

RSpec.describe "Archivar riesgos en lugar de eliminarlos", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }

  def make(role, name)
    User.create!(email: "#{name.parameterize}@test.local", password: "Faro#2026", name: name, role: role,
                 organization: organization)
  end

  let(:marta) { make(:risk_manager, "Marta Soler") }
  let(:diego) { make(:treatment_owner, "Diego Ruiz") }

  def build_risk(title, **attrs)
    Risk.create!({ organization: organization, asset: asset, risk_category: :datos, title: title, threat: test_threat,
                   vulnerability: vulnerability, description: "d", risk_owner: diego, treatment_owner: diego,
                   inherent_likelihood: 5, inherent_impact: 5 }.merge(attrs))
  end

  around { |example| PaperTrail.request(enabled: true) { example.run } }

  let!(:kept) { build_risk("Sigue activo") }
  let!(:risk) do
    build_risk("Riesgo a archivar", treatment_deadline: 2.days.ago.to_date, validation_status: :pending,
                                    status: :pending_validation).tap do |r|
      control = UnifiedControl.create!(code: "C-01", title: "c", description: "d", control_type: :preventive)
      RiskControl.create!(risk: r, unified_control: control, status: :implemented, effectiveness: :high)
      Notification.create!(user: diego, risk: r, kind: :risk_assigned)
    end
  end

  def archive(user, reason = "Duplicado de otro riesgo")
    sign_in user
    patch archive_risk_path(risk), params: { archive_reason: reason }
    risk.reload
  end

  def page_codes(path, selector = "body")
    get path
    Nokogiri::HTML(response.body).at_css(selector).text
  end

  describe "archivar y desarchivar" do
    %i[risk_manager admin].each do |role|
      it "#{role} archiva con motivo y queda registrado quién y cuándo" do
        user = role == :risk_manager ? marta : make(:admin, "Admin")
        archive(user)
        expect(risk).to have_attributes(archived?: true, archived_by: user, archive_reason: "Duplicado de otro riesgo")
        expect(risk.archived_at).to be_within(1.minute).of(Time.current)
      end
    end

    it "el motivo es obligatorio" do
      archive(marta, "  ")
      expect(risk.archived?).to be(false)
      expect(flash[:alert]).to eq("Indica el motivo para archivar el riesgo.")
    end

    it "el responsable del riesgo, un validador y Consulta no pueden archivar ni desarchivar" do
      [diego, make(:validator, "Ana"), make(:viewer, "Comite")].each do |user|
        expect(archive(user).archived?).to be(false), user.name
      end
      archive(marta)
      sign_in diego
      patch unarchive_risk_path(risk)
      expect(risk.reload.archived?).to be(true)
    end

    it "ya no se puede eliminar un riesgo" do
      sign_in marta
      delete risk_path(risk)
      expect(Risk.exists?(risk.id)).to be(true)
    end

    it "desarchivar lo devuelve a la lista" do
      archive(marta)
      patch unarchive_risk_path(risk)
      expect(risk.reload).to have_attributes(archived_at: nil, archived_by: nil, archive_reason: nil)
      expect(page_codes(risks_path)).to include(risk.risk_code)
    end
  end

  describe "un riesgo archivado" do
    before { archive(marta) }

    it "no aparece en la lista, salvo con el filtro «Archivados»" do
      expect(page_codes(risks_path, "table")).not_to include(risk.risk_code)
      text = page_codes(risks_path(archivados: 1), "table")
      expect(text).to include(risk.risk_code)
      expect(text).not_to include(kept.risk_code)
    end

    it "no aparece en la matriz ni en el panel" do
      expect(page_codes(risk_matrix_path, "main")).not_to include(risk.risk_code)
      get root_path
      chart = JSON.parse(Nokogiri::HTML(response.body).at_css("#category-chart-data").text)
      expect(chart["categories"].sum { |c| c["count"] }).to eq(1)
      expect(response.body).not_to include(risk.risk_code) # ni en vencidos ni en el sininho
    end

    it "no genera avisos ni notificaciones nuevas" do
      expect(Risk.notifications_for(marta).map { |i| i[:risk] }).not_to include(risk)
      RiskNotifier.risk_assigned(risk, make(:treatment_owner, "Otra"), by: marta)
      expect(Notification.where(risk: risk).count).to eq(1)
    end

    it "sigue accesible por enlace, en solo lectura y con el motivo a la vista" do
      get risk_path(risk)
      expect(response).to have_http_status(:ok)
      notice = Nokogiri::HTML(response.body).at_css("[data-archived-notice]").text.squish
      expect(notice).to include("Archivado el", "por Marta Soler", "Motivo: Duplicado de otro riesgo")

      patch risk_path(risk), params: { risk: { title: "Cambiado" } }
      expect(risk.reload.title).to eq("Riesgo a archivar")
      expect(flash[:alert]).to eq("Riesgo archivado: desarchívalo para modificarlo.")
    end

    it "conserva controles, notificaciones e historial" do
      expect(risk.risk_controls.count).to eq(1)
      expect(Notification.where(risk: risk).count).to eq(1)
      expect(risk.versions.count).to be >= 2
    end

    it "sus notificaciones salen del sininho pero siguen en el historial, marcadas" do
      sign_in diego
      get risks_path
      expect(Nokogiri::HTML(response.body).css("[data-notification-id]")).to be_empty
      expect(page_codes(notifications_path, "table")).to include(risk.risk_code, "(archivado)")
    end

    it "entra en la exportación solo con el filtro activo" do
      get risks_path(format: :csv)
      codes = CSV.parse(response.body.delete_prefix("﻿"), headers: true, col_sep: ";").map { |r| r["Risk ID"] }
      expect(codes).to eq([kept.risk_code])

      get risks_path(format: :csv, archivados: 1)
      codes = CSV.parse(response.body.delete_prefix("﻿"), headers: true, col_sep: ";").map { |r| r["Risk ID"] }
      expect(codes).to eq([risk.risk_code])
    end

    it "aparece en frase en la Auditoría y en el Historial, también al desarchivar" do
      patch unarchive_risk_path(risk)
      get audit_path
      audit = Nokogiri::HTML(response.body).css("[data-audit-sentence]").map { |e| e.text.squish }
      expect(audit).to include("Marta Soler archivó el riesgo #{risk.risk_code}: motivo «Duplicado de otro riesgo».",
                               "Marta Soler desarchivó el riesgo #{risk.risk_code}.")
      get risk_path(risk, tab: "historial")
      history = Nokogiri::HTML(response.body).css("[data-audit-sentence]").map { |e| e.text.squish }
      expect(history.first(2)).to eq(["Marta Soler desarchivó el riesgo #{risk.risk_code}.",
                                      "Marta Soler archivó el riesgo #{risk.risk_code}: motivo «Duplicado de otro riesgo»."])
    end

    it "en Usuarios se marca como archivado y en Activos no cuenta" do
      sign_in make(:admin, "Admin")
      expect(page_codes(users_path, "table")).to include("#{risk.risk_code} (archivado)")
      get activos_path
      expect(Nokogiri::HTML(response.body).at_css("table tbody tr").text.squish).to end_with("1 Editar")
    end
  end
end
