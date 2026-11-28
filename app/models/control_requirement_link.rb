class ControlRequirementLink < ApplicationRecord
  belongs_to :unified_control
  belongs_to :framework_requirement

  validates :unified_control_id, uniqueness: { scope: :framework_requirement_id }
end
