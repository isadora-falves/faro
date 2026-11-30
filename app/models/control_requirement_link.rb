class ControlRequirementLink < ApplicationRecord
  belongs_to :unified_control
  belongs_to :framework_requirement

  enum :coverage, { total: 0, partial: 1 }, prefix: :coverage, validate: true

  validates :unified_control_id, uniqueness: { scope: :framework_requirement_id }
end
