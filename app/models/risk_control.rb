class RiskControl < ApplicationRecord
  belongs_to :risk
  belongs_to :unified_control

  enum effectiveness: { none: 0, low: 1, medium: 2, high: 3 }, _prefix: :effectiveness
  enum status: { existing: 0, planned: 1, implemented: 2 }, _prefix: :status

  validates :unified_control_id, uniqueness: { scope: :risk_id }

  scope :implemented, -> { where(status: statuses[:implemented]) }

  has_paper_trail
end
