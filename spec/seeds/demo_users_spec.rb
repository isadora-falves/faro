require "rails_helper"

RSpec.describe "Usuarios de demostración (db/seeds.rb)" do
  include ActiveSupport::Testing::TimeHelpers

  def run_seeds
    original, $stdout = $stdout, StringIO.new
    load Rails.root.join("db/seeds.rb").to_s
  ensure
    $stdout = original
  end

  it "fija password_changed_at en hoy, también para cuentas ya existentes" do
    run_seeds
    User.update_all(password_changed_at: 1.year.ago) # rubocop:disable Rails/SkipsModelValidations
    run_seeds

    demo = User.where("email LIKE ?", "%@arcanube-demo.test")
    expect(demo.map { |u| u.password_changed_at.to_date }.uniq).to eq([Date.current])
    expect(demo.select(&:password_expired?)).to be_empty
  end

  it "las versiones que crea quedan como «Carga inicial de datos»" do
    PaperTrail.request(enabled: true) { run_seeds }
    expect(PaperTrail::Version.distinct.pluck(:whodunnit)).to eq([AuditDescription::SEED_WHODUNNIT])
  end

  it "la contraseña de demostración sigue siendo Faro#2026" do
    run_seeds
    expect(User.find_by!(email: "admin@arcanube-demo.test").valid_password?("Faro#2026")).to be(true)
  end
end
