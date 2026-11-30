class RiskControlsController < ApplicationController
  def update
    @risk = policy_scope(Risk).find(params[:risk_id])
    if @risk.archived?
      redirect_to risk_path(@risk, tab: "controles"), alert: RiskPolicy::ARCHIVED_NOTICE
      return
    end
    authorize @risk, :update?

    if policy(@risk).locked_by_validation?
      redirect_to risk_path(@risk, tab: "controles"), alert: RiskPolicy::LOCKED_NOTICE
      return
    end

    unless policy(@risk).permitted_attributes.include?(:asset_id)
      redirect_to risk_path(@risk, tab: "controles"), alert: "No tienes permiso para editar el catálogo de controles de este riesgo."
      return
    end

    errors = []
    (params[:risk_controls] || {}).each do |unified_control_id, attrs|
      associated = ActiveModel::Type::Boolean.new.cast(attrs[:associated])
      risk_control = @risk.risk_controls.find_or_initialize_by(unified_control_id: unified_control_id)

      if associated
        risk_control.status = attrs[:status]
        risk_control.effectiveness = attrs[:effectiveness]
        unless risk_control.save
          code = risk_control.unified_control&.code || unified_control_id
          errors << "No se pudo guardar el control #{code}: #{risk_control.errors.full_messages.to_sentence}"
        end
      elsif risk_control.persisted?
        risk_control.destroy
      end
    end

    @risk.touch(:updated_at)
    if errors.any?
      redirect_to risk_path(@risk, tab: "controles"), alert: errors.join(" · ")
    else
      redirect_to risk_path(@risk, tab: "controles"), notice: "Catálogo de controles actualizado."
    end
  end
end
