class RisksController < ApplicationController
  before_action :set_risk, only: %i[show update submit_validation archive unarchive]

  def index
    # «Archivados» muestra (y exporta) solo los archivados; si no, solo los activos
    @archived_view = params[:archivados] == "1"
    base = policy_scope(Risk)
    @archived_count = base.archived.count
    @q = (@archived_view ? base.archived : base.unarchived)
         .includes(:asset, :risk_owner, :treatment_owner, :archived_by).ransack(params[:q])
    @q.sorts = "created_at desc" if @q.sorts.empty?
    @risks = @q.result

    respond_to do |format|
      format.html
      # Mismo alcance que la lista: permisos (policy_scope) y filtros aplicados
      format.csv { send_export(:csv, "text/csv") }
      format.xlsx { send_export(:xlsx, Mime[:xlsx].to_s) }
    end
  end

  def show
    authorize @risk
    @tab = params[:tab].presence || "activo"
    @policy = policy(@risk)
    calculator = RiskCalculator.new(@risk)
    @suggested_residual = calculator.suggested_residual
    @suggested_level = calculator.level_for(*@suggested_residual.values_at(:likelihood, :impact))
    lookup = AuditDescription::Lookup.new
    # Versiones del riesgo y de sus controles (también de los ya desasociados)
    @history = PaperTrail::Version.where(item_type: "Risk", item_id: @risk.id)
                                  .or(PaperTrail::Version.where(item_type: "RiskControl", risk_id: @risk.id))
                                  .reorder(created_at: :desc, id: :desc)
                                  .map { |version| AuditDescription.new(version, lookup) }
                                  .reject(&:technical_only?)

    respond_to do |format|
      format.html
      format.pdf do
        render pdf: "riesgo_#{@risk.risk_code}",
               template: "risks/show_pdf",
               formats: [:html],
               layout: "pdf"
      end
    end
  end

  def new
    @risk = Risk.new(organization: current_user.organization)
    authorize @risk
  end

  def create
    @risk = Risk.new(risk_params_for_create)
    @risk.organization = current_user.organization
    @risk.created_by = current_user
    @risk.updated_by = current_user
    authorize @risk

    if @risk.save
      RiskNotifier.risk_created(@risk, by: current_user)
      redirect_to @risk, notice: "Riesgo creado. Continúa completando las demás pestañas."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    if @risk.archived?
      redirect_to risk_path(@risk, tab: params[:tab]), alert: RiskPolicy::ARCHIVED_NOTICE
      return
    end

    authorize @risk
    @risk.updated_by = current_user

    if policy(@risk).locked_by_validation?
      redirect_to risk_path(@risk, tab: params[:tab]), alert: RiskPolicy::LOCKED_NOTICE
      return
    end

    permitted = policy(@risk).permitted_attributes
    attrs = params.require(:risk).permit(*permitted)

    if attrs.to_h.empty?
      redirect_to @risk, alert: "No tienes permiso para editar estos campos."
      return
    end

    if attrs.key?(:status) && attrs[:status] != @risk.status &&
       !policy(@risk).assignable_statuses.include?(attrs[:status])
      redirect_to risk_path(@risk, tab: params[:tab]), alert: "No puedes cambiar el riesgo a ese estado."
      return
    end

    @risk.assign_attributes(attrs)
    @risk.apply_validation_decision(current_user) if @risk.validation_status_changed?

    if @risk.save
      notify_new_owners
      redirect_to risk_path(@risk, tab: params[:tab]), notice: "Cambios guardados."
    else
      redirect_to risk_path(@risk, tab: params[:tab]), alert: @risk.errors.full_messages.to_sentence
    end
  end

  def submit_validation
    authorize @risk

    if @risk.update(validation_status: :pending, status: :pending_validation, updated_by: current_user,
                    validated_by: nil, validated_at: nil)
      redirect_to risk_path(@risk, tab: "validacion"), notice: "Riesgo enviado a validación."
    else
      redirect_to risk_path(@risk, tab: "validacion"), alert: @risk.errors.full_messages.to_sentence
    end
  end

  def archive
    authorize @risk
    if @risk.archive(current_user, params[:archive_reason])
      redirect_to @risk, notice: "Riesgo archivado."
    else
      redirect_to @risk, alert: "Indica el motivo para archivar el riesgo."
    end
  end

  def unarchive
    authorize @risk
    @risk.unarchive(current_user)
    redirect_to @risk, notice: "Riesgo desarchivado."
  end

  private

  # Avisa a quien pasa a ser responsable del riesgo o del tratamiento
  def notify_new_owners
    RiskNotifier.risk_assigned(@risk, @risk.risk_owner, by: current_user) if @risk.saved_change_to_risk_owner_id?
    return unless @risk.saved_change_to_treatment_owner_id?

    RiskNotifier.risk_assigned(@risk, @risk.treatment_owner, by: current_user)
  end

  def send_export(extension, type)
    export = RiskRegisterExport.new(@risks)
    data = extension == :csv ? export.to_csv : export.to_xlsx
    send_data data, filename: export.filename(extension), type: type, disposition: "attachment"
  end

  def set_risk
    @risk = policy_scope(Risk).find(params[:id])
  end

  def risk_params_for_create
    params.require(:risk).permit(
      :asset_id, :risk_category, :title, :threat_id, :threat_scenario, :vulnerability_id, :description,
      :risk_owner_id, :inherent_likelihood, :inherent_impact, :inherent_rationale
    )
  end
end
