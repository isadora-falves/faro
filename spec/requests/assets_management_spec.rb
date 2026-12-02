require "rails_helper"

RSpec.describe "Página Activos", type: :request do
  let(:organization) { Organization.create!(name: "Org de prueba") }
  let!(:cloud) { AssetType.create!(name: "Servicio cloud") }
  let!(:dns) { AssetType.create!(name: "Dominio/DNS") }

  def make(role)
    User.create!(email: "#{role}@test.local", password: "Faro#2026", name: role.to_s.humanize, role: role,
                 organization: organization)
  end

  let(:manager) { make(:risk_manager) }
  let!(:asset) { Asset.create!(organization: organization, asset_type: cloud, name: "ArcaPedidos", criticality: :high) }

  describe "acceso" do
    %i[admin risk_manager].each do |role|
      it "#{role} entra y ve el enlace en el menú" do
        sign_in(role == :risk_manager ? manager : make(role))
        get activos_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(%(href="#{activos_path}"), "ArcaPedidos")
      end
    end

    %i[treatment_owner validator viewer].each do |role|
      it "#{role} no puede entrar ni crear, y no ve el enlace" do
        sign_in make(role)
        get activos_path
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to start_with("No tienes permiso")

        post activos_path, params: { asset: { name: "X", asset_type_id: cloud.id, criticality: "low" } }
        expect(Asset.find_by(name: "X")).to be_nil

        get root_path
        expect(response.body).not_to include(%(href="#{activos_path}"))
      end
    end
  end

  describe "activos" do
    before { sign_in manager }

    it "crea un activo con tipo, criticidad y propietario" do
      post activos_path, params: { asset: { name: "Dominio arcanube.es", asset_type_id: dns.id, criticality: "high",
                                            owner_id: manager.id, description: "Dominio principal" } }
      expect(response).to redirect_to(activos_path)
      expect(Asset.find_by!(name: "Dominio arcanube.es"))
        .to have_attributes(asset_type: dns, criticality: "high", owner: manager, organization: organization)
    end

    it "edita un activo" do
      patch activo_path(asset), params: { asset: { name: "ArcaPedidos v2", criticality: "medium" } }
      expect(asset.reload).to have_attributes(name: "ArcaPedidos v2", criticality: "medium")
    end

    it "muestra los errores si falta el nombre o la criticidad no existe" do
      post activos_path, params: { asset: { name: "", asset_type_id: cloud.id, criticality: "inventada" } }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Nombre", "no es un valor válido")
    end
  end

  describe "catálogo de tipos" do
    before { sign_in manager }

    it "crea y renombra tipos" do
      post asset_types_path, params: { asset_type: { name: "Equipamiento físico" } }
      expect(AssetType.find_by(name: "Equipamiento físico")).to be_present

      patch asset_type_path(dns), params: { asset_type: { name: "Dominio y DNS" } }
      expect(dns.reload.name).to eq("Dominio y DNS")
    end

    it "no deja crear un tipo repetido" do
      post asset_types_path, params: { asset_type: { name: "Servicio cloud" } }
      expect(AssetType.where(name: "Servicio cloud").count).to eq(1)
      expect(flash[:alert]).to be_present
    end

    it "elimina un tipo sin activos, pero no uno en uso" do
      delete asset_type_path(dns)
      expect(AssetType.exists?(dns.id)).to be(false)

      delete asset_type_path(cloud)
      expect(AssetType.exists?(cloud.id)).to be(true)
      expect(flash[:alert]).to include("tiene activos")
    end

    it "otros perfiles no pueden gestionar tipos" do
      sign_in make(:viewer)
      post asset_types_path, params: { asset_type: { name: "Nuevo" } }
      expect(AssetType.find_by(name: "Nuevo")).to be_nil
    end
  end

  it "el seed incluye los tipos nuevos" do
    original, $stdout = $stdout, StringIO.new
    load Rails.root.join("db/seeds.rb").to_s
    $stdout = original
    expect(AssetType.pluck(:name)).to include("Equipamiento físico", "Dominio/DNS", "Identidades y cuentas")
  end
end
