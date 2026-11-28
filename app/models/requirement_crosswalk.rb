class RequirementCrosswalk < ApplicationRecord
  belongs_to :requirement_a, class_name: "FrameworkRequirement"
  belongs_to :requirement_b, class_name: "FrameworkRequirement"

  enum equivalence_degree: { inexistente: 0, partial: 1, total: 2 }

  validates :justification, presence: true
  validate :requirements_must_differ

  private

  def requirements_must_differ
    return unless requirement_a_id.present? && requirement_a_id == requirement_b_id

    errors.add(:requirement_b_id, "não pode ser igual ao requirement_a")
  end
end
