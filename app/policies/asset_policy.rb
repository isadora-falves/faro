# Página Activos: solo Gestor de riesgos y Admin
class AssetPolicy < ApplicationPolicy
  def index? = manage?
  def create? = manage?
  def update? = manage?

  private

  def manage? = user.admin? || user.risk_manager?
end
