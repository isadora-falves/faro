# La auditoría global (/auditoria) es solo para Admin y Gestor de riesgos.
# El Historial de cada riesgo se rige por RiskPolicy#show?.
class AuditPolicy < ApplicationPolicy
  def index?
    user.admin? || user.risk_manager?
  end
end
