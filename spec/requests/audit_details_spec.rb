require "rails_helper"

RSpec.describe "Detalle de los cambios auditados", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }
  let(:admin) do
    User.create!(email: "admin@test.local", password: "faro1234", name: "Admin", role: :admin,
                 organization: organization)
  end
  let(:risk) do
    Risk.create!(organization: organization, asset: asset, risk_category: :acceso, title: "Antes", threat: "t",
                 vulnerability: vulnerability, description: "d", risk_owner: admin,
                 inherent_likelihood: 3, inherent_impact: 3)
  end

  around { |example| PaperTrail.request(enabled: true) { example.run } }

  before do
    risk.update!(title: "Después", treatment_deadline: Date.new(2027, 1, 15), validated_at: Time.current)
    sign_in admin
  end

  it "el changeset se puede leer, incluidas fechas y horas" do
    expect(risk.versions.last.changeset.keys).to include("title", "treatment_deadline", "validated_at", "updated_at")
  end

  it "la auditoría muestra qué cambió" do
    get audit_path
    expect(response.body).to include("title: &quot;Antes&quot; → &quot;Después&quot;", "treatment_deadline:")
  end

  it "la pestaña Historial muestra qué cambió" do
    get risk_path(risk, tab: "historial")
    expect(response.body).to include("<strong>title:</strong> &quot;Antes&quot; → &quot;Después&quot;")
  end
end
