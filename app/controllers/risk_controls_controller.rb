class RiskControlsController < ApplicationController
  def update
    @risk = policy_scope(Risk).find(params[:risk_id])
    authorize @risk, :update?

    unless policy(@risk).permitted_attributes.include?(:asset_id)
      redirect_to risk_path(@risk, tab: "controles"), alert: "No tienes permiso para editar el catálogo de controles de este riesgo."
      return
    end

    (params[:risk_controls] || {}).each do |unified_control_id, attrs|
      associated = ActiveModel::Type::Boolean.new.cast(attrs[:associated])
      risk_control = @risk.risk_controls.find_or_initialize_by(unified_control_id: unified_control_id)

      if associated
        risk_control.status = attrs[:status]
        risk_control.effectiveness = attrs[:effectiveness]
        risk_control.save
      elsif risk_control.persisted?
        risk_control.destroy
      end
    end

    @risk.touch(:updated_at)
    redirect_to risk_path(@risk, tab: "controles"), notice: "Catálogo de controles actualizado."
  end
end
