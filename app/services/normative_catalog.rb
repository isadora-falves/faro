# Clasifica requisitos y controles del catálogo ISO/IEC 27001 × DORA en
# duplicidades, complementarios y específicos (docs/metodologia-riesgo.md).
#
# Requisito:
# - duplicidad: tiene una correspondencia «Total» con el otro marco
# - específico: es el que exige de más en una correspondencia «Inexistente» y no
#   tiene ninguna total o parcial, o no se relaciona con el otro marco
# - complementario: tiene una correspondencia «Parcial», o comparte un control
#   del catálogo unificado con requisitos del otro marco
#
# Control: duplicidad si cubre una pareja con correspondencia total;
# complementario si cubre ambos marcos; específico si cubre uno solo.
class NormativeCatalog
  ISO = "ISO27001".freeze
  DORA = "DORA".freeze

  RELATIONSHIP_LABELS = {
    duplicate: "Duplicidad", complementary: "Complementario", specific: "Específico"
  }.freeze

  attr_reader :requirements, :crosswalks, :controls

  def initialize
    @requirements = FrameworkRequirement.includes(:framework, unified_controls: { framework_requirements: :framework })
                                        .to_a
    @crosswalks = RequirementCrosswalk.includes(requirement_a: :framework, requirement_b: :framework).to_a
    @controls = UnifiedControl.includes(control_requirement_links: { framework_requirement: :framework }).order(:code).to_a
  end

  def requirement_relationship(requirement)
    requirement_relationships.fetch(requirement.id)
  end

  def control_relationship(control)
    frameworks = control.control_requirement_links.map { |link| link.framework_requirement.framework.code }.uniq
    return :specific if frameworks.size < 2

    ids = control.control_requirement_links.map(&:framework_requirement_id)
    duplicate = crosswalks.any? { |c| c.total? && ids.include?(c.requirement_a_id) && ids.include?(c.requirement_b_id) }
    duplicate ? :duplicate : :complementary
  end

  # { duplicate: n, complementary: n, specific: n } de un marco
  def counts(framework_code)
    of_framework(framework_code).map { |r| requirement_relationship(r) }.tally
                                .reverse_merge(duplicate: 0, complementary: 0, specific: 0)
  end

  def specific_requirements(framework_code)
    of_framework(framework_code).select { |r| requirement_relationship(r) == :specific }
                                .sort_by { |r| natural_key(r.code) }
  end

  def of_framework(framework_code) = requirements.select { |r| r.framework.code == framework_code }

  # Respuesta a «¿La ISO 27001 certificada garantiza cumplir con DORA?»
  def iso_covers_dora_summary
    dora = counts(DORA)
    total = of_framework(DORA).size
    specific = specific_requirements(DORA).map { |r| "#{r.code} #{r.title}" }
    "No del todo. De los #{total} requisitos DORA mapeados, #{dora[:duplicate]} tienen un equivalente " \
      "total en la ISO 27001 (duplicidad), #{dora[:complementary]} solo uno parcial (complementarios: " \
      "la ISO aporta evidencia, pero DORA exige más o algo distinto) y #{specific_phrase(dora[:specific], specific)}. " \
      "La certificación ISO es una buena base, pero no basta para cumplir DORA."
  end

  def natural_key(code) = code.to_s.scan(/\d+|\D+/).map { |part| part.match?(/\d/) ? [0, part.to_i] : [1, part] }

  private

  def specific_phrase(count, names)
    verb, noun = count == 1 ? ["tiene", "específico"] : ["tienen", "específicos"]
    "#{count} no #{verb} equivalente (#{noun}#{": #{names.join(', ')}" if names.any?})"
  end

  def requirement_relationships
    @requirement_relationships ||= requirements.to_h { |r| [r.id, classify(r)] }
  end

  def classify(requirement)
    own = crosswalks.select { |c| [c.requirement_a_id, c.requirement_b_id].include?(requirement.id) }
    return :duplicate if own.any?(&:total?)
    return :complementary if own.any?(&:partial?)
    return :specific if own.any? { |c| c.uncovered_requirement == requirement }

    shares_control = requirement.unified_controls.any? do |control|
      control.framework_requirements.any? { |other| other.framework_id != requirement.framework_id }
    end
    shares_control ? :complementary : :specific
  end
end
