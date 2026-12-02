require "rails_helper"
require Rails.root.join("db/migrate/20261130005213_create_threats.rb").to_s

RSpec.describe "Catálogo de amenazas", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let(:asset_type) { AssetType.create!(name: "Tipo") }
  let!(:asset) { Asset.create!(organization: organization, asset_type: asset_type, name: "A", criticality: :high) }
  let!(:vulnerability) { Vulnerability.create!(title: "v", description: "d", source: "Interno") }
  let(:manager) do
    User.create!(email: "rm@test.local", password: "Faro#2026", name: "Gestora", role: :risk_manager,
                 organization: organization)
  end

  before do
    Threat.load_catalog!
    sign_in manager
  end

  it "incluye las amenazas pedidas, cada una con referencia marcada para verificar" do
    names = Threat.pluck(:name)
    expect(names).to include("Secuestro de dominio/DNS", "Robo de credenciales/cuentas", "Phishing e ingeniería social",
                             "Ransomware y software malicioso", "Caída de proveedor TIC", "Error humano",
                             "Acceso no autorizado", "Fuga de datos")
    expect(Threat.where.not(name: "Otra (revisar)").pluck(:description)).to all(start_with("[VERIFICAR"))
  end

  it "el formulario ofrece el catálogo agrupado por origen y el escenario opcional" do
    get new_risk_path
    page = Nokogiri::HTML(response.body)
    expect(page.css('select[name="risk[threat_id]"] optgroup').map { |g| g["label"] })
      .to include("Ataques intencionados", "De origen industrial")
    expect(page.at_css('input[name="risk[threat_scenario]"]')).to be_present
  end

  def create_risk(threat_attrs)
    post risks_path, params: { risk: {
      title: "Nuevo", asset_id: asset.id, risk_category: "acceso", risk_owner_id: manager.id, description: "d",
      vulnerability_id: vulnerability.id, inherent_likelihood: 3, inherent_impact: 3, **threat_attrs
    } }
  end

  it "crea el riesgo con la amenaza del catálogo y el escenario" do
    phishing = Threat.find_by!(name: "Phishing e ingeniería social")
    create_risk(threat_id: phishing.id, threat_scenario: "Correo falso al equipo de soporte")
    expect(Risk.last).to have_attributes(threat: phishing, threat_scenario: "Correo falso al equipo de soporte")
  end

  it "exige elegir una amenaza del catálogo" do
    expect { create_risk(threat_scenario: "Solo texto") }.not_to change(Risk, :count)
    expect(response).to have_http_status(:unprocessable_entity)
  end

  describe "migración de las amenazas de texto libre" do
    {
      "Interrupción prolongada del proveedor de infraestructura cloud" => "Caída de proveedor TIC",
      "Cuenta de ex-empleado con acceso no revocado" => "Acceso no autorizado",
      "Campaña de phishing dirigida a agentes de soporte" => "Phishing e ingeniería social",
      "Acceso no autorizado a datos de pedidos" => "Acceso no autorizado",
      "Corrupción silenciosa de copias de seguridad" => "Pérdida o corrupción de información",
      "Explotación de una vulnerabilidad conocida de inyección SQL para eludir la autenticación" =>
        "Explotación de vulnerabilidades de software",
      "Secuestro del dominio en el registrador" => "Secuestro de dominio/DNS",
      "Texto que no corresponde a nada" => "Otra (revisar)"
    }.each do |text, threat|
      it "«#{text}» → #{threat}" do
        expect(CreateThreats.match(text)).to eq(threat)
        expect(Threat.exists?(name: threat)).to be(true)
      end
    end
  end
end
