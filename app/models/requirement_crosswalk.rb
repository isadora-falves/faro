# Correspondencia entre un requisito ISO 27001 (A) y uno DORA (B)
class RequirementCrosswalk < ApplicationRecord
  belongs_to :requirement_a, class_name: "FrameworkRequirement"
  belongs_to :requirement_b, class_name: "FrameworkRequirement"

  enum :equivalence_degree, { inexistente: 0, partial: 1, total: 2 }, validate: true
  # Qué requisito exige más: equivalentes, A, B, o alcance distinto (ninguno contiene al otro)
  enum :direction, { equivalent: 0, a_stricter: 1, b_stricter: 2, different_scope: 3 }, validate: true

  validates :justification, presence: true
  validate :requirements_must_differ

  # Duplicidad (total), complementario (parcial) o laguna: lo exige solo un marco
  def relationship
    { "total" => :duplicate, "partial" => :complementary, "inexistente" => :specific }.fetch(equivalence_degree)
  end

  # En una laguna, el requisito que el otro marco no cubre
  def uncovered_requirement
    return unless inexistente?

    b_stricter? ? requirement_b : requirement_a
  end

  private

  def requirements_must_differ
    return unless requirement_a_id.present? && requirement_a_id == requirement_b_id

    errors.add(:requirement_b_id, "no puede ser el mismo requisito")
  end
end
