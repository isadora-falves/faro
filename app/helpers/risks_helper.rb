module RisksHelper
  LEVEL_LABELS = { "low" => "Bajo", "medium" => "Medio", "high" => "Alto", "critical" => "Crítico" }.freeze
  LEVEL_CLASSES = {
    "low" => "bg-good-bg text-good", "medium" => "bg-warn-bg text-warn",
    "high" => "bg-warn-bg text-warn", "critical" => "bg-crit-bg text-crit"
  }.freeze
  STATUS_LABELS = {
    "identified" => "Identificado", "under_assessment" => "En evaluación",
    "treatment_planned" => "Tratamiento planificado", "in_treatment" => "En tratamiento",
    "pending_validation" => "Pendiente de validación", "validated" => "Validado",
    "closed" => "Cerrado", "accepted" => "Aceptado"
  }.freeze
  VALIDATION_LABELS = {
    "not_submitted" => "No enviado", "pending" => "Pendiente",
    "approved" => "Aprobado", "rejected" => "Rechazado"
  }.freeze
  STRATEGY_LABELS = {
    "accept" => "Aceptar", "mitigate" => "Mitigar", "avoid" => "Evitar", "transfer" => "Transferir"
  }.freeze
  CATEGORY_LABELS = {
    "acceso" => "Acceso", "proveedores" => "Proveedores TIC", "continuidad" => "Continuidad",
    "datos" => "Datos", "resiliencia" => "Resiliencia"
  }.freeze
  CONTROL_TYPE_LABELS = {
    "preventive" => "Preventivo", "detective" => "Detectivo",
    "corrective" => "Correctivo", "recovery" => "Recuperación", "directive" => "Directivo"
  }.freeze
  EFFECTIVENESS_LABELS = { "none" => "Ninguna", "low" => "Baja", "medium" => "Media", "high" => "Alta" }.freeze
  CONTROL_STATUS_LABELS = {
    "existing" => "Existente", "planned" => "Planificado", "implemented" => "Implementado"
  }.freeze
  EQUIVALENCE_LABELS = { "inexistente" => "Inexistente", "partial" => "Parcial", "total" => "Total" }.freeze
  DIRECTION_LABELS = {
    "equivalent" => "Equivalentes", "a_stricter" => "ISO exige más", "b_stricter" => "DORA exige más",
    "different_scope" => "Alcance distinto"
  }.freeze
  RELATIONSHIP_CLASSES = {
    duplicate: "bg-good-bg text-good", complementary: "bg-accent-soft text-accent-ink", specific: "bg-crit-bg text-crit"
  }.freeze

  def direction_label(direction) = DIRECTION_LABELS.fetch(direction.to_s, direction.to_s)

  def relationship_badge(relationship)
    tag.span(NormativeCatalog::RELATIONSHIP_LABELS.fetch(relationship), class: "badge #{RELATIONSHIP_CLASSES.fetch(relationship)}")
  end
  CRITICALITY_LABELS = { "low" => "Baja", "medium" => "Media", "high" => "Alta" }.freeze
  ROLE_LABELS = {
    "admin" => "Admin", "risk_manager" => "Gestor de riesgos",
    "treatment_owner" => "Responsable de tratamiento", "validator" => "Validador", "viewer" => "Consulta"
  }.freeze

  def risk_level_label(level) = LEVEL_LABELS.fetch(level.to_s, "—")
  def risk_level_badge_class(level) = "badge #{LEVEL_CLASSES.fetch(level.to_s, 'bg-bg text-ink-soft')}"
  def risk_status_label(status) = STATUS_LABELS.fetch(status.to_s, status.to_s)
  def risk_validation_label(status) = VALIDATION_LABELS.fetch(status.to_s, status.to_s)
  def risk_strategy_label(strategy) = STRATEGY_LABELS.fetch(strategy.to_s, "—")
  def risk_category_label(category) = CATEGORY_LABELS.fetch(category.to_s, category.to_s)
  def control_type_label(type) = CONTROL_TYPE_LABELS.fetch(type.to_s, type.to_s)
  def control_effectiveness_label(eff) = EFFECTIVENESS_LABELS.fetch(eff.to_s, eff.to_s)
  def control_status_label(status) = CONTROL_STATUS_LABELS.fetch(status.to_s, status.to_s)
  def equivalence_label(degree) = EQUIVALENCE_LABELS.fetch(degree.to_s, degree.to_s)
  def criticality_label(level) = CRITICALITY_LABELS.fetch(level.to_s, "—")
  def role_label(role) = ROLE_LABELS.fetch(role.to_s, role.to_s.humanize)

  EVENT_LABELS = { "create" => "Creación", "update" => "Modificación", "destroy" => "Eliminación" }.freeze
  def paper_trail_event_label(event) = EVENT_LABELS.fetch(event.to_s, event.to_s.capitalize)

  ITEM_TYPE_LABELS = { "Risk" => "Riesgo", "RiskControl" => "Control de riesgo", "Asset" => "Activo" }.freeze
  def audited_item_type_label(type) = ITEM_TYPE_LABELS.fetch(type.to_s, type.to_s)

  MATRIX_CELL_CLASSES = {
    "low" => "bg-good-bg border-good", "medium" => "bg-warn-bg border-warn opacity-70",
    "high" => "bg-warn-bg border-warn", "critical" => "bg-crit-bg border-crit"
  }.freeze

  # Color de la celda según los límites de nivel configurados para la organización
  def matrix_cell_class(likelihood, impact)
    @matrix_calculator ||= RiskCalculator.new(Risk.new(organization: current_user.organization))
    MATRIX_CELL_CLASSES.fetch(@matrix_calculator.level_for(likelihood, impact).to_s, "bg-bg border-border")
  end

  def options_for_enum(hash)
    hash.map { |key, label| [label, key] }
  end
end
