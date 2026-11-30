# Catálogo de amenazas (MAGERIT v3 / ISO 27005), cargado de db/seed_data/threats.csv.
# Las referencias normativas están marcadas para verificar contra el texto oficial.
class Threat < ApplicationRecord
  has_many :risks, dependent: :restrict_with_error

  enum :origin, { natural: 0, industrial: 1, error: 2, attack: 3 }, validate: true

  ORIGIN_LABELS = {
    "natural" => "Desastres naturales", "industrial" => "De origen industrial",
    "error" => "Errores y fallos no intencionados", "attack" => "Ataques intencionados"
  }.freeze

  validates :name, presence: true, uniqueness: true

  CATALOG_FILE = Rails.root.join("db/seed_data/threats.csv")

  # Crea o actualiza el catálogo desde el CSV (lo usan db/seeds.rb y los specs)
  def self.load_catalog!
    require "csv"
    CSV.foreach(CATALOG_FILE, headers: true) do |row|
      find_or_initialize_by(name: row["name"])
        .update!(origin: row["origin"], reference: row["reference"], description: row["description"])
    end
  end

  # Para el desplegable agrupado por origen, como en MAGERIT
  def self.grouped_for_select
    order(:name).group_by(&:origin).sort_by { |origin, _| origins[origin] }
                .map { |origin, threats| [ORIGIN_LABELS.fetch(origin), threats.map { |t| [t.name, t.id] }] }
  end
end
