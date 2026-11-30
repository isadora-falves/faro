# Catálogo de tipos de activo: lo gestionan Gestor de riesgos y Admin
class AssetTypePolicy < ApplicationPolicy
  def create? = manage?
  def update? = manage?
  def destroy? = manage?

  private

  def manage? = user.admin? || user.risk_manager?
end
