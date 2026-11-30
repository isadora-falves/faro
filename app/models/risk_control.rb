class RiskControl < ApplicationRecord
  belongs_to :risk
  belongs_to :unified_control

  enum :effectiveness, { none: 0, low: 1, medium: 2, high: 3 }, prefix: :effectiveness, validate: true
  enum :status, { existing: 0, planned: 1, implemented: 2 }, prefix: :status, validate: true

  validates :unified_control_id, uniqueness: { scope: :risk_id }

  # Controles que ya operan: los existentes antes del análisis y los implementados
  # como tratamiento. Los planificados todavía no reducen el riesgo.
  IN_PLACE_STATUSES = %w[existing implemented].freeze

  scope :implemented, -> { where(status: statuses[:implemented]) }
  scope :in_place, -> { where(status: IN_PLACE_STATUSES) }

  has_paper_trail meta: { risk_id: :risk_id }
end
