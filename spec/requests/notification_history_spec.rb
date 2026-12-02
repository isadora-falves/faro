require "rails_helper"

RSpec.describe "Sininho y historial de notificaciones", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset) { Asset.create!(organization: organization, asset_type: AssetType.create!(name: "T"), name: "A") }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }

  def make(role, name)
    User.create!(email: "#{name}@test.local", password: "Faro#2026", name: name, role: role, organization: organization)
  end

  let(:manager) { make(:risk_manager, "gestora") }
  let(:owner) { make(:treatment_owner, "responsable") }

  def build_risk(title, risk_owner: manager)
    Risk.create!(organization: organization, asset: asset, risk_category: :datos, title: title, threat: test_threat,
                 vulnerability: vulnerability, description: "d", risk_owner: risk_owner,
                 inherent_likelihood: 2, inherent_impact: 2)
  end

  # n notificaciones, una por riesgo y un minuto más reciente cada una
  def notify_owner(count)
    count.times.map do |i|
      risk = build_risk("Riesgo #{i + 1}", risk_owner: owner)
      travel_to(Time.zone.local(2026, 11, 1, 9) + i.minutes) { Notification.create!(user: owner, risk: risk, kind: :risk_assigned) }
    end
  end

  def bell
    get risks_path
    Nokogiri::HTML(response.body).at_css('[data-controller="dropdown"]')
  end

  before { sign_in owner }

  it "el sininho muestra las 20 notificaciones más recientes, leídas o no, y «Ver todas»" do
    notifications = notify_owner(23)
    notifications.last.mark_read!
    items = bell.css("[data-notification-id]").map { |n| n["data-notification-id"].to_i }

    expect(items).to eq(notifications.reverse.first(20).map(&:id))
    expect(bell.at_css("[data-notification-badge]").text.to_i).to eq(22) # no leídas, no solo las 20
    expect(bell.at_css("a[href='#{notifications_path}']").text).to include("Ver todas")
  end

  it "«Ver todas» lista el historial completo, paginado de 25 en 25, sin borrar nada" do
    notifications = notify_owner(30)
    notifications.first(5).each(&:mark_read!)

    get notifications_path
    page = Nokogiri::HTML(response.body)
    expect(page.css("[data-notification-row]").size).to eq(25)
    expect(page.text).to include("30 notificaciones")
    expect(page.at_css("[data-notification-row]")["data-notification-row"].to_i).to eq(notifications.last.id)

    get notifications_path(page: 2)
    nav = Nokogiri::HTML(response.body).at_css("nav.pagy")
    expect(nav["aria-label"]).not_to eq("Pages") # navegación en español
    expect(nav.at_css("a[rel='prev']")["href"]).to include("page=1")
    rows = Nokogiri::HTML(response.body).css("[data-notification-row]")
    expect(rows.map { |r| r["data-notification-row"].to_i }).to eq(notifications.first(5).reverse.map(&:id))
    expect(rows.map { |r| r.text.squish }).to all(include("Vista"))
    expect(Notification.count).to eq(30)
  end

  it "desde el historial se abre una notificación y se marcan todas como leídas" do
    first = notify_owner(2).first
    get notifications_path
    expect(response.body).to include(read_notification_path(first), read_all_notifications_path)

    patch read_all_notifications_path
    expect(owner.notifications.unread).to be_empty
    expect(owner.notifications.count).to eq(2)
  end

  it "no muestra notificaciones de riesgos que el usuario ya no puede abrir, ni de otras personas" do
    visible = notify_owner(1).first
    hidden_risk = build_risk("Ya no es mío")
    Notification.create!(user: owner, risk: hidden_risk, kind: :risk_assigned) # no es responsable de este riesgo
    Notification.create!(user: manager, risk: visible.risk, kind: :risk_registered)

    get notifications_path
    rows = Nokogiri::HTML(response.body).css("[data-notification-row]")
    expect(rows.map { |r| r["data-notification-row"].to_i }).to eq([visible.id])
    expect(bell.css("[data-notification-id]").size).to eq(1)
  end
end
