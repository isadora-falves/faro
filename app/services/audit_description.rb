# Describe en español, para personas, lo que hizo un usuario en una versión de
# PaperTrail (riesgos, controles de un riesgo y activos). Devuelve la frase como
# una lista de piezas, texto o LongText, para que la vista escape todo y muestre
# los textos largos recortados con «ver más» (ver AuditsHelper).
class AuditDescription
  # Texto largo escrito por un usuario: se muestra el inicio y «ver más»
  class LongText
    LIMIT = 80

    attr_reader :text

    def initialize(text)
      @text = text.to_s
    end

    def long? = text.length > LIMIT
    def short = text.truncate(LIMIT, separator: " ")
  end

  # Nombres de usuarios, activos, etc., memorizados para toda la página
  class Lookup
    def initialize
      @cache = Hash.new { |hash, klass| hash[klass] = {} }
      @calculators = {}
    end

    def user(id) = find(User, id, &:name)
    def asset(id) = find(Asset, id, &:name)
    def vulnerability(id) = find(Vulnerability, id, &:select_label)
    def threat(id) = find(Threat, id, &:name)
    def control(id) = find(UnifiedControl, id, &:code)
    def risk(id) = find(Risk, id, &:risk_code)

    def level(organization_id, likelihood, impact)
      @calculators[organization_id] ||= RiskCalculator.new(Risk.new(organization_id: organization_id))
      @calculators[organization_id].level_for(likelihood, impact)
    end

    private

    def find(klass, id)
      return if id.blank?

      store = @cache[klass]
      return store[id.to_s] if store.key?(id.to_s)

      record = klass.find_by(id: id)
      store[id.to_s] = record && yield(record)
    end
  end

  # Nunca se describen: identificadores, fechas técnicas y valores calculados
  # (la puntuación se muestra junto al nivel, a partir de probabilidad e impacto)
  HIDDEN = %w[
    id organization_id created_at updated_at created_by_id updated_by_id risk_code
    inherent_risk_score residual_risk_score target_residual_score inherent_risk_level residual_risk_level
  ].freeze
  LONG_TEXTS = %w[description inherent_rationale residual_rationale treatment_actions validation_evidence].freeze
  USER_FIELDS = %w[risk_owner_id treatment_owner_id acceptance_owner_id validated_by_id owner_id].freeze
  TREATMENT_FIELDS = %w[
    risk_treatment_strategy treatment_owner_id treatment_deadline acceptance_owner_id
    target_residual_likelihood target_residual_impact treatment_actions
  ].freeze
  VALIDATION_FIELDS = %w[validation_status validation_evidence validated_by_id validated_at].freeze
  INHERENT_FIELDS = %w[inherent_likelihood inherent_impact].freeze
  ARCHIVE_FIELDS = %w[archived_at archived_by_id archive_reason].freeze
  RESIDUAL_FIELDS = %w[residual_likelihood residual_impact].freeze

  ENUM_LABELS = {
    "Risk" => {
      "risk_category" => RisksHelper::CATEGORY_LABELS, "status" => RisksHelper::STATUS_LABELS,
      "validation_status" => RisksHelper::VALIDATION_LABELS,
      "risk_treatment_strategy" => RisksHelper::STRATEGY_LABELS
    },
    "RiskControl" => {
      "status" => RisksHelper::CONTROL_STATUS_LABELS, "effectiveness" => RisksHelper::EFFECTIVENESS_LABELS
    },
    "Asset" => { "criticality" => RisksHelper::CRITICALITY_LABELS }
  }.freeze

  FIELD_LABELS = {
    "title" => "el título", "asset_id" => "el activo", "risk_category" => "la categoría",
    "risk_owner_id" => "el responsable del riesgo", "threat" => "la amenaza", "threat_id" => "la amenaza",
    "threat_scenario" => "el escenario de la amenaza",
    "vulnerability_id" => "la vulnerabilidad", "description" => "la descripción",
    "inherent_rationale" => "la justificación del riesgo inherente",
    "residual_rationale" => "la justificación del riesgo residual", "status" => "el estado",
    "last_review_date" => "la última revisión", "next_review_date" => "la próxima revisión",
    "name" => "el nombre", "criticality" => "la criticidad", "asset_type_id" => "el tipo de activo",
    "owner_id" => "el propietario", "effectiveness" => "la efectividad"
  }.freeze

  # Autor que db/seeds.rb registra en sus versiones
  SEED_WHODUNNIT = "db:seed".freeze

  attr_reader :version

  def initialize(version, lookup = Lookup.new)
    @version = version
    @lookup = lookup
    # Un texto vacío del formulario equivale a «sin valor»: nil → "" no es un cambio
    @changes = version.changeset.to_h.stringify_keys
                      .transform_values { |pair| pair.map { |v| v.is_a?(String) && v.strip.empty? ? nil : v } }
                      .reject { |_field, (from, to)| from == to }
    @before = version.object.present? ? PaperTrail.serializer.load(version.object).to_h.stringify_keys : {}
    @after = @before.merge(@changes.transform_values(&:last))
    # Al crear, PaperTrail omite los campos que quedan con su valor por defecto
    @after = column_defaults.merge(@after) if version.event == "create"
  end

  # Solo cambió algo técnico (p. ej. un touch de updated_at): no se lista
  def technical_only?
    version.event == "update" && (@changes.keys - HIDDEN).empty?
  end

  def actor
    return "Carga inicial de datos" if version.whodunnit == SEED_WHODUNNIT

    @lookup.user(version.whodunnit) || "Sistema"
  end

  def pieces
    phrases = case version.item_type
              when "Risk" then risk_phrases
              when "RiskControl" then [control_phrase]
              when "Asset" then [asset_phrase]
              else [["modificó #{version.item_type} ##{version.item_id}"]]
              end.compact
    phrases = [["actualizó el registro"]] if phrases.empty?

    [actor, " ", *join(phrases, "; "), "."]
  end

  private

  # ---- Riesgos ----

  def risk_phrases
    case version.event
    when "create" then [risk_created]
    when "destroy" then [["eliminó el riesgo #{@before['risk_code']} «#{@before['title']}»"]]
    else risk_updates
    end
  end

  def risk_created
    text = "creó el riesgo #{@after['risk_code']} «#{@after['title']}» " \
           "(#{enum_label('risk_category', @after['risk_category'])}), " \
           "con nivel inherente #{level_text(@after['inherent_likelihood'], @after['inherent_impact'])}"
    text += " y responsable #{user(@after['risk_owner_id'])}" if @after["risk_owner_id"]
    [text]
  end

  def risk_updates
    changed = @changes.keys - HIDDEN
    absorbed = VALIDATION_FIELDS + TREATMENT_FIELDS + INHERENT_FIELDS + RESIDUAL_FIELDS
    # Al enviar o decidir la validación, el servidor también cambia estado y fechas
    absorbed += %w[status last_review_date next_review_date] if validation_step?
    # Al evaluar, el modelo recalcula la revisión: se dice junto a la evaluación
    evaluated = changed.intersect?(INHERENT_FIELDS + RESIDUAL_FIELDS) && !validation_step?
    absorbed += %w[last_review_date next_review_date] if evaluated

    phrases = []
    phrases << archive_phrase if changed.include?("archived_at")
    absorbed += ARCHIVE_FIELDS
    phrases << validation_phrase if changed.intersect?(VALIDATION_FIELDS)
    phrases << treatment_phrase if changed.intersect?(TREATMENT_FIELDS)
    phrases << inherent_phrase if changed.intersect?(INHERENT_FIELDS)
    phrases << residual_phrase if changed.intersect?(RESIDUAL_FIELDS)
    if evaluated && @changes.key?("next_review_date") && @after["next_review_date"]
      phrases << ["fijó la próxima revisión para el #{date(@after['next_review_date'])}"]
    end
    (changed - absorbed).each { |field| phrases << field_phrase(field) }
    phrases.compact
  end

  # «archivó el riesgo R-008: motivo «…»» / «desarchivó el riesgo R-008»
  def archive_phrase
    code = @after["risk_code"]
    return ["desarchivó el riesgo #{code}"] if @after["archived_at"].nil?

    ["archivó el riesgo #{code}: motivo ", long(@after["archive_reason"])]
  end

  def validation_step?
    @changes.key?("validation_status") &&
      %w[pending approved rejected].include?(enum_key("validation_status", @changes["validation_status"].last))
  end

  def validation_phrase
    evidence = @after["validation_evidence"].presence
    unless @changes.key?("validation_status")
      return @changes.key?("validation_evidence") ? ["actualizó la evidencia de validación: ", long(evidence)] : nil
    end

    case enum_key("validation_status", @changes["validation_status"].last)
    when "pending" then ["envió el riesgo a validación"]
    when "not_submitted" then ["retiró el riesgo de validación"]
    else decision_phrase(evidence)
    end
  end

  def decision_phrase(evidence)
    verb = enum_key("validation_status", @after["validation_status"]) == "approved" ? "aprobó" : "rechazó"
    phrase = ["#{verb} la validación"]
    phrase += [" con evidencia: ", long(evidence)] if evidence
    phrase << "; próxima revisión #{date(@after['next_review_date'])}" if @after["next_review_date"]
    phrase
  end

  def treatment_phrase
    items = []
    items << ["estrategia #{enum_label('risk_treatment_strategy', @after['risk_treatment_strategy'])}"] if changed?("risk_treatment_strategy")
    items << ["responsable #{user(@after['treatment_owner_id']) || 'sin asignar'}"] if changed?("treatment_owner_id")
    items << ["fecha límite #{date(@after['treatment_deadline'])}"] if changed?("treatment_deadline")
    items << ["responsable de la aceptación #{user(@after['acceptance_owner_id']) || 'sin asignar'}"] if changed?("acceptance_owner_id")
    if changed?("target_residual_likelihood") || changed?("target_residual_impact")
      items << ["residual objetivo #{level_text(@after['target_residual_likelihood'], @after['target_residual_impact'])}"]
    end
    items << ["acciones: ", long(@after["treatment_actions"])] if changed?("treatment_actions")

    verb = @before["risk_treatment_strategy"].nil? ? "definió el tratamiento: " : "actualizó el tratamiento: "
    [verb, *join(items, ", ")]
  end

  def inherent_phrase
    from = level_text(@before["inherent_likelihood"], @before["inherent_impact"])
    to = level_text(@after["inherent_likelihood"], @after["inherent_impact"])
    ["reevaluó el riesgo inherente de #{from} a #{to}"]
  end

  def residual_phrase
    from = level_text(@before["residual_likelihood"], @before["residual_impact"])
    to = level_text(@after["residual_likelihood"], @after["residual_impact"])
    return ["quitó el riesgo residual (antes: #{from})"] if @after["residual_likelihood"].nil?
    return ["confirmó el riesgo residual: #{to}"] if @before["residual_likelihood"].nil?

    ["cambió el riesgo residual de #{from} a #{to}"]
  end

  # ---- Controles del riesgo y activos ----

  def control_phrase
    code = @lookup.control(@after["unified_control_id"] || @before["unified_control_id"]) || "(control eliminado)"
    risk = @lookup.risk(@after["risk_id"] || @before["risk_id"]) || "(riesgo eliminado)"

    case version.event
    when "create"
      ["asoció el control #{code} (#{enum_label('status', @after['status'])}, " \
       "efectividad #{enum_label('effectiveness', @after['effectiveness'])}) al riesgo #{risk}"]
    when "destroy" then ["desasoció el control #{code} del riesgo #{risk}"]
    else ["cambió el control #{code} del riesgo #{risk}: #{arrow_items.join(', ')}"]
    end
  end

  def asset_phrase
    name = @after["name"] || @before["name"]
    case version.event
    when "create" then ["creó el activo «#{name}»"]
    when "destroy" then ["eliminó el activo «#{name}»"]
    else ["cambió el activo «#{name}»: #{arrow_items.join(', ')}"]
    end
  end

  # «estado Existente → Implementado» para cada campo visible que cambió
  def arrow_items
    (@changes.keys - HIDDEN).map do |field|
      from, to = @changes[field]
      noun = FIELD_LABELS.fetch(field, field.humanize.downcase).sub(/\A(el|la) /, "")
      "#{noun} #{format_value(field, from)} → #{format_value(field, to)}"
    end
  end

  # ---- Campos sueltos y formato ----

  def field_phrase(field)
    from, to = @changes[field]
    label = FIELD_LABELS.fetch(field, field.humanize.downcase)
    return ["cambió #{label}: ", long(to)] if LONG_TEXTS.include?(field) && to.present?
    return ["definió #{label}: #{format_value(field, to)}"] if from.nil?
    return ["quitó #{label} (antes: #{format_value(field, from)})"] if to.nil?

    ["cambió #{label} de #{format_value(field, from)} a #{format_value(field, to)}"]
  end

  def format_value(field, value)
    return "—" if value.nil?
    return user(value) || "usuario ##{value}" if USER_FIELDS.include?(field)
    return "«#{@lookup.asset(value) || "##{value}"}»" if field == "asset_id"
    return "«#{@lookup.vulnerability(value) || "##{value}"}»" if field == "vulnerability_id"
    return "«#{@lookup.threat(value) || "##{value}"}»" if field == "threat_id"
    return enum_label(field, value) if enum_labels.key?(field)
    return date(value) if value.is_a?(Date) || value.is_a?(Time)
    return "«#{value}»" if value.is_a?(String)

    value.to_s
  end

  def column_defaults
    version.item_type.safe_constantize&.column_defaults&.compact || {}
  end

  def changed?(field) = @changes.key?(field)
  def user(id) = @lookup.user(id)
  def long(text) = LongText.new(text)
  def enum_labels = ENUM_LABELS.fetch(version.item_type, {})

  # PaperTrail devuelve los enums como texto o, en registros borrados, como número
  def enum_key(field, value)
    return value.to_s unless value.is_a?(Integer)

    version.item_type.constantize.defined_enums.fetch(field, {}).key(value)
  end

  def enum_label(field, value)
    return "—" if value.nil?

    key = enum_key(field, value)
    enum_labels.fetch(field, {}).fetch(key, key)
  end

  def date(value)
    value = Date.parse(value) if value.is_a?(String)
    value&.strftime("%d/%m/%Y") || "—"
  end

  # «Alto (3×4 = 12)»
  def level_text(likelihood, impact)
    return "—" unless likelihood && impact

    organization_id = @after["organization_id"] || @before["organization_id"]
    level = @lookup.level(organization_id, likelihood, impact)
    "#{RisksHelper::LEVEL_LABELS.fetch(level.to_s, '—')} (#{likelihood}×#{impact} = #{likelihood * impact})"
  end

  def join(groups, separator)
    groups.each_with_index.flat_map { |group, i| i.zero? ? group : [separator, *group] }
  end
end
