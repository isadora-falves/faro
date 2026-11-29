# La auditoría respeta la misma visibilidad que la lista de riesgos: quien no
# ve un riesgo tampoco ve sus cambios, ni los de sus controles o su activo.
class AuditPolicy < ApplicationPolicy
  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.all if user.admin? || user.risk_manager? || user.viewer?

      risks = RiskPolicy::Scope.new(user, Risk).resolve

      scope.where(item_type: "Risk", item_id: risks.select(:id))
           .or(scope.where(item_type: "RiskControl", item_id: RiskControl.where(risk_id: risks.select(:id)).select(:id)))
           .or(scope.where(item_type: "Asset", item_id: risks.select(:asset_id)))
    end
  end
end
