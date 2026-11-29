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
    @critical_count = Risk.where(inherent_risk_level: :critical).count
    @overdue_count = Risk.overdue_treatments.count
    @dora_coverage = coverage_for("DORA")
    @iso_coverage = coverage_for("ISO27001")
    @matrix_kind = params[:matriz] == "residual" ? "residual" : "inherent"
    @matrix = build_matrix(@matrix_kind)
    @radar = build_radar
    @upcoming = Risk.overdue_treatments.or(Risk.upcoming_treatments)
                     .order(:treatment_deadline).limit(6)
  end

  def load_tratamiento
    scope = Risk.where(treatment_owner: current_user)
    @active_count = scope.where.not(status: %w[closed validated accepted]).count
    @overdue_count = scope.merge(Risk.overdue_treatments).count
    @my_treatments = scope.where.not(status: %w[closed validated accepted])
                           .order(:treatment_deadline)
  end

  def load_validacion
    pending = Risk.where(validation_status: :pending).not_involving(current_user)
    @pending_count = pending.count
    @validated_month_count = Risk.where(validation_status: :approved)
                                  .where(validated_at: Time.current.beginning_of_month..).count
    @pending_validations = pending.order(:updated_at)
    @recent_validations = Risk.where(validation_status: :approved)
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
                                  .distinct.count

    ((covered.to_f / total) * 100).round
  end

  # kind: "inherent" o "residual" (solo cuentan los riesgos con residual evaluado)
  def build_matrix(kind)
    counts = Risk.group(:"#{kind}_likelihood", :"#{kind}_impact").count
    (1..5).to_a.reverse.map do |likelihood|
      (1..5).map do |impact|
        { likelihood: likelihood, impact: impact, count: counts[[likelihood, impact]] || 0 }
      end
    end
  end

  def build_radar
    inherent = Risk.group(:risk_category).maximum(:inherent_risk_score)
    residual = Risk.group(:risk_category).maximum(:residual_risk_score)

    inherent_series = {}
    residual_series = {}
    Risk.risk_categories.each_key do |category|
      label = RisksHelper::CATEGORY_LABELS.fetch(category, category)
      inherent_series[label] = inherent[category] || 0
      residual_series[label] = residual[category] || 0
    end

    { "Inherente" => inherent_series, "Residual" => residual_series }
  end
end
