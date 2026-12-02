require "rails_helper"

# La próxima revisión se calcula cada vez que el riesgo se evalúa, por el nivel
# residual o, si no hay, por el inherente (docs/metodologia-riesgo.md, §7)
RSpec.describe Risk, "revisión periódica" do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset) { Asset.create!(organization: organization, asset_type: AssetType.create!(name: "T"), name: "A") }
  let(:owner) do
    User.create!(email: "o@test.local", password: "Faro#2026", name: "O", role: :risk_manager, organization: organization)
  end
  let(:today) { Date.new(2026, 11, 30) }

  before { travel_to(today.in_time_zone.change(hour: 10)) }
  after { travel_back }

  def build(**attrs)
    Risk.create!({ organization: organization, asset: asset, risk_category: :acceso, title: "R", threat: test_threat,
                   vulnerability: Vulnerability.create!(title: "v", description: "d", source: "Interno"),
                   description: "d", risk_owner: owner, inherent_likelihood: 4, inherent_impact: 5 }.merge(attrs))
  end

  it "al crear el riesgo usa el nivel inherente (Crítico: 1 mes)" do
    expect(build).to have_attributes(last_review_date: today, next_review_date: today + 1.month)
  end

  it "al confirmar el residual usa el nivel residual (Medio: 6 meses)" do
    risk = build
    travel 10.days
    risk.update!(residual_likelihood: 2, residual_impact: 3)
    expect(risk).to have_attributes(last_review_date: today + 10.days, next_review_date: today + 10.days + 6.months)
  end

  it "al reevaluar el inherente sin residual vuelve a calcularla (Alto: 3 meses)" do
    risk = build
    risk.update!(inherent_likelihood: 3, inherent_impact: 4)
    expect(risk.next_review_date).to eq(today + 3.months)
  end

  it "con residual, reevaluar el inherente sigue usando el residual (Bajo: 12 meses)" do
    risk = build(residual_likelihood: 1, residual_impact: 2)
    risk.update!(inherent_likelihood: 5)
    expect(risk.next_review_date).to eq(today + 12.months)
  end

  it "editar otros campos no cambia las fechas" do
    risk = build
    travel 5.days
    risk.update!(title: "Otro título", treatment_actions: "Acciones")
    expect(risk.reload).to have_attributes(last_review_date: today, next_review_date: today + 1.month)
  end

  it "respeta las fechas fijadas explícitamente en la misma operación" do
    risk = build(last_review_date: today - 2.days, next_review_date: today + 1.year)
    expect(risk).to have_attributes(last_review_date: today - 2.days, next_review_date: today + 1.year)
  end
end
