class RiskMethodologyParam < ApplicationRecord
  belongs_to :organization

  validates :name, presence: true

  # Limiares padrão (1-25): Baixo 1-4 / Médio 5-9 / Alto 10-15 / Crítico 16-25.
  # Parametrizável por organização — ver app/services/risk_calculator.rb.
  DEFAULT_THRESHOLDS = {
    "low" => [1, 4],
    "medium" => [5, 9],
    "high" => [10, 15],
    "critical" => [16, 25]
  }.freeze

  def thresholds
    risk_level_thresholds.presence || DEFAULT_THRESHOLDS
  end
end
