require "rails_helper"

RSpec.describe "Catálogo normativo ISO/IEC 27001 × DORA", type: :request do
  def run_seeds
    original, $stdout = $stdout, StringIO.new
    load Rails.root.join("db/seeds.rb").to_s
  ensure
    $stdout = original
  end

  before { run_seeds }

  let(:catalog) { NormativeCatalog.new }

  def requirement(framework, code) = FrameworkRequirement.joins(:framework).find_by!(frameworks: { code: framework }, code: code)

  def crosswalk(iso_code, dora_code)
    RequirementCrosswalk.find_by!(requirement_a: requirement("ISO27001", iso_code), requirement_b: requirement("DORA", dora_code))
  end

  describe "contenido de db/seed_data" do
    it "carga solo ISO 27001 y DORA, con los números del análisis" do
      expect(Framework.pluck(:code)).to contain_exactly("ISO27001", "DORA")
      expect(FrameworkRequirement.joins(:framework).group("frameworks.code").count).to eq("ISO27001" => 47, "DORA" => 23)
      expect([RequirementCrosswalk.count, UnifiedControl.count, ControlRequirementLink.count]).to eq([45, 23, 81])
    end

    it "cita DORA por apartado y retira el «Art.9» genérico" do
      expect(FrameworkRequirement.pluck(:code)).to include("Art.9.2", "Art.9.4.b", "Art.9.4.c", "Art.9.4.f", "Cl.6.1.2")
      expect(FrameworkRequirement.exists?(code: "Art.9")).to be(false)
    end

    it "marca todos los textos como verificados o pendientes de verificar, y no arrastra contenido de PCI DSS ni de KronoPay" do
      expect(FrameworkRequirement.pluck(:summary)).to all(start_with("[VERIFICAR"))
      expect(RequirementCrosswalk.pluck(:justification)).to all(start_with("[VERIFICAR").or(start_with("[Verificado")))
      expect(UnifiedControl.pluck(:description)).to all(start_with("[VERIFICAR"))
      texts = Dir[Rails.root.join("db/seed_data/*.csv")].map { |f| File.read(f) }.join
      expect(texts).not_to match(/\b(PCI|KronoPay|CDE|PAN|ASV|HSM)\b|Banco de España/)
    end

    it "el archivo de origen no está dentro del repositorio" do
      expect(Dir[Rails.root.join("**/normative_data.rb")]).to be_empty
    end
  end

  describe "controles que usa el seed de riesgos" do
    {
      "C-01" => ["preventive", /identidades y derechos de acceso/i, %w[A.5.15 Art.9.4.c]],
      "C-07" => ["directive", /terceros TIC/i, %w[A.5.19 Art.28 Art.30]],
      "C-12" => ["recovery", /continuidad/i, %w[A.5.30 Art.11 Art.12]],
      "C-15" => ["corrective", /incidentes/i, %w[A.5.24 Art.17 Art.19]]
    }.each do |code, (type, title, requirements)|
      it "#{code} conserva su significado y su tipo" do
        control = UnifiedControl.find_by!(code: code)
        expect(control).to have_attributes(control_type: type, title: title)
        expect(control.framework_requirements.pluck(:code)).to include(*requirements)
      end
    end

    it "las pruebas de resiliencia son los Art. 24-26 y no el 11, que es respuesta y recuperación" do
      expect(requirement("DORA", "Art.11").title).to eq("Respuesta y recuperación")
      expect(UnifiedControl.find_by!(code: "C-12").framework_requirements.pluck(:code)).not_to include("Art.24", "Art.25", "Art.26")
      expect(UnifiedControl.find_by!(code: "C-20").framework_requirements.pluck(:code)).to include("Art.24", "Art.25", "Art.26")
    end
  end

  describe "correspondencias corregidas" do
    it "A.5.15 ↔ Art.9.4.c no es total" do
      expect(crosswalk("A.5.15", "Art.9.4.c")).to have_attributes(equivalence_degree: "partial", direction: "a_stricter")
    end

    it "A.5.24 ↔ Art.19 es parcial: DORA añade la notificación" do
      expect(crosswalk("A.5.24", "Art.19")).to have_attributes(equivalence_degree: "partial", direction: "b_stricter")
    end

    it "A.8.24 ↔ Art.9.2 y A.5.35 ↔ Art.24 son parciales: DORA exige más" do
      expect(crosswalk("A.8.24", "Art.9.2")).to have_attributes(equivalence_degree: "partial", direction: "b_stricter")
      expect(crosswalk("A.5.35", "Art.24")).to have_attributes(equivalence_degree: "partial", direction: "b_stricter")
      expect(RequirementCrosswalk.partial.count).to eq(41)
      expect(RequirementCrosswalk.b_stricter.count).to eq(22)
    end

    it "A.5.24 ↔ Art.17 es parcial: ambos son el control/artículo paraguas del proceso de incidentes" do
      expect(crosswalk("A.5.24", "Art.17")).to have_attributes(equivalence_degree: "partial", direction: "b_stricter")
    end

    it "A.8.24 ↔ Art.9.4.d deja de ser total: solo cubre la mitad de protección de claves" do
      expect(crosswalk("A.8.24", "Art.9.4.d")).to have_attributes(equivalence_degree: "partial", direction: "b_stricter")
      expect(crosswalk("A.8.5", "Art.9.4.d")).to have_attributes(equivalence_degree: "partial", direction: "a_stricter")
    end

    it "A.5.35 ↔ Art.26 (TLPT) es inexistente" do
      expect(crosswalk("A.5.35", "Art.26")).to have_attributes(equivalence_degree: "inexistente", direction: "b_stricter")
    end
  end

  describe "clasificación" do
    it "cuenta duplicidades, complementarios y específicos por marco" do
      expect(catalog.counts("ISO27001")).to eq(duplicate: 3, complementary: 41, specific: 3)
      expect(catalog.counts("DORA")).to eq(duplicate: 3, complementary: 19, specific: 1)
      expect(catalog.specific_requirements("ISO27001").map(&:code)).to eq(%w[A.5.34 A.8.11 A.8.12])
      expect(catalog.specific_requirements("DORA").map(&:code)).to eq(%w[Art.26])
    end

    it "en una laguna solo es específico el requisito que el otro marco no cubre" do
      expect(catalog.requirement_relationship(requirement("DORA", "Art.26"))).to eq(:specific)
      expect(catalog.requirement_relationship(requirement("ISO27001", "A.5.35"))).to eq(:complementary)
    end

    it "clasifica los controles" do
      relationships = catalog.controls.to_h { |c| [c.code, catalog.control_relationship(c)] }
      expect(relationships.values.tally).to eq(duplicate: 3, complementary: 19, specific: 1)
      expect(relationships.select { |_, r| r == :duplicate }.keys).to contain_exactly("C-13", "C-16", "C-18")
      expect(relationships["C-11"]).to eq(:specific)
    end
  end

  describe "página Catálogo" do
    before do
      sign_in User.create!(email: "v@test.local", password: "Faro#2026", name: "V", role: :viewer)
    end

    it "responde con números si la ISO certificada garantiza DORA" do
      get catalogo_path
      summary = Nokogiri::HTML(response.body).at_css("[data-catalog-summary]").text.squish
      expect(summary).to include("¿La ISO 27001 certificada garantiza cumplir con DORA?",
                                 "De los 23 requisitos DORA mapeados, 3 tienen un equivalente total",
                                 "19 solo uno parcial", "1 no tiene equivalente (específico: Art.26")
    end

    it "filtra el crosswalk por relación" do
      get catalogo_path(relacion: "specific")
      rows = Nokogiri::HTML(response.body).css("[data-crosswalk] tbody tr")
      expect(rows.size).to eq(1)
      expect(rows.first.text.squish).to include("A.5.35", "Art.26", "Inexistente", "DORA exige más", "Específico")

      get catalogo_path(relacion: "duplicate")
      expect(Nokogiri::HTML(response.body).css("[data-crosswalk] tbody tr").size).to eq(3)
    end

    it "muestra los requisitos específicos y la relación y cobertura de cada control" do
      get catalogo_path
      page = Nokogiri::HTML(response.body)
      expect(page.at_css("[data-specific-requirements]").text).to include("A.8.12", "Art.26")
      control = page.at_css('[data-control="C-20"]').text.squish
      expect(control).to include("Complementario", "DORA Art.26 · parcial")
    end
  end

  describe "volver a sembrar sincroniza con los CSV" do
    it "retira requisitos y controles obsoletos, pero conserva un control que usan riesgos" do
      obsolete = FrameworkRequirement.create!(framework: Framework.find_by!(code: "DORA"), code: "Art.99", title: "t", summary: "s")
      unused = UnifiedControl.create!(code: "C-90", title: "Viejo", description: "d", control_type: :preventive)
      used = UnifiedControl.create!(code: "C-91", title: "En uso", description: "d", control_type: :preventive)
      RiskControl.create!(risk: Risk.first, unified_control: used, status: :planned, effectiveness: :low)

      run_seeds

      expect(FrameworkRequirement.exists?(obsolete.id)).to be(false)
      expect(UnifiedControl.exists?(unused.id)).to be(false)
      expect(UnifiedControl.exists?(used.id)).to be(true)
      expect(RequirementCrosswalk.count).to eq(45)
    end
  end
end
