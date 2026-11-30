class DashboardController < ApplicationController
  def index
    @tier = current_user.access_tier

    case @tier
    when "gestion"
      load_gestion
    when "tratamiento"
      load_tratamiento
    when "validacion"
      load_validacion
    end
  end

  private

  def load_gestion
    @critical_count = Risk.unarchived.where(inherent_risk_level: :critical).count
    @overdue_count = Risk.unarchived.overdue_treatments.count
    @dora_coverage = coverage_for("DORA")
    @iso_coverage = coverage_for("ISO27001")
    @matrix_kind = params[:matriz] == "residual" ? "residual" : "inherent"
    @matrix = build_matrix(@matrix_kind)
    @category_chart = build_category_chart
    @upcoming = Risk.unarchived.overdue_treatments.or(Risk.unarchived.upcoming_treatments)
                     .order(:treatment_deadline).limit(6)
  end

  def load_tratamiento
    scope = Risk.unarchived.where(treatment_owner: current_user)
    @active_count = scope.where.not(status: %w[closed validated accepted]).count
    @overdue_count = scope.merge(Risk.unarchived.overdue_treatments).count
    @my_treatments = scope.where.not(status: %w[closed validated accepted])
                           .order(:treatment_deadline)
  end

  def load_validacion
    pending = Risk.unarchived.where(validation_status: :pending).not_involving(current_user)
    @pending_count = pending.count
    @validated_month_count = Risk.unarchived.where(validation_status: :approved)
                                  .where(validated_at: Time.current.beginning_of_month..).count
    @pending_validations = pending.order(:updated_at)
    @recent_validations = Risk.unarchived.where(validation_status: :approved)
                               .order(validated_at: :desc).limit(5)
  end

  def coverage_for(framework_code)
    framework = Framework.find_by(code: framework_code)
    return 0 unless framework

    total = framework.framework_requirements.count
    return 0 if total.zero?

    covered = FrameworkRequirement.where(framework: framework)
                                  .joins(control_requirement_links: { unified_control: :risk_controls })
                                  .where(risk_controls: { status: RiskControl.statuses.values_at(*RiskControl::IN_PLACE_STATUSES) })
                                  .where(risk_controls: { risk_id: Risk.unarchived.select(:id) })
                                  .distinct.count

    ((covered.to_f / total) * 100).round
  end

  # kind: "inherent" o "residual" (solo cuentan los riesgos con residual evaluado)
  def build_matrix(kind)
    counts = Risk.unarchived.group(:"#{kind}_likelihood", :"#{kind}_impact").count
    (1..5).to_a.reverse.map do |likelihood|
      (1..5).map do |impact|
        { likelihood: likelihood, impact: impact, count: counts[[likelihood, impact]] || 0 }
      end
    end
  end

  # Peor caso por categoría (ver docs/metodologia-riesgo.md). Un riesgo sin residual
  # confirmado cuenta en el residual con su valor inherente, nunca como 0.
  def build_category_chart
    rows = Risk.unarchived.group(:risk_category).pluck(
      :risk_category, Arel.sql("COUNT(*)"), Arel.sql("MAX(inherent_risk_score)"),
      Arel.sql("MAX(COALESCE(residual_risk_score, inherent_risk_score))"),
      Arel.sql("COUNT(*) FILTER (WHERE residual_risk_score IS NULL)")
    ).index_by(&:first)

    with_risks, without_risks = Risk.risk_categories.keys.partition { |category| rows.key?(category) }
    categories = with_risks.map do |category|
      _, count, inherent, residual, without_residual = rows[category]
      { label: RisksHelper::CATEGORY_LABELS.fetch(category, category), count: count,
        inherent: inherent, residual: residual, without_residual: without_residual }
    end

    { categories: categories, empty: without_risks.map { |c| RisksHelper::CATEGORY_LABELS.fetch(c, c) } }
  end
end
