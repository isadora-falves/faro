require "rails_helper"

RSpec.describe User, type: :model do
  describe "#access_tier" do
    it "agrupa admin, risk_manager y viewer en 'gestion'" do
      expect(User.new(role: :admin).access_tier).to eq("gestion")
      expect(User.new(role: :risk_manager).access_tier).to eq("gestion")
      expect(User.new(role: :viewer).access_tier).to eq("gestion")
    end

    it "treatment_owner cae en 'tratamiento'" do
      expect(User.new(role: :treatment_owner).access_tier).to eq("tratamiento")
    end

    it "validator cae en 'validacion'" do
      expect(User.new(role: :validator).access_tier).to eq("validacion")
    end
  end

  describe "validaciones" do
    it "exige nombre" do
      user = User.new(email: "a@b.com", password: "faro1234", role: :viewer)
      expect(user).not_to be_valid
      expect(user.errors[:name]).to be_present
    end
  end
end
