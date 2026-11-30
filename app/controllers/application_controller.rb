class ApplicationController < ActionController::Base
  include Pundit::Authorization

  before_action :authenticate_user!
  before_action :set_paper_trail_whodunnit
  before_action :require_password_change, if: :user_signed_in?, unless: :devise_controller?

  rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized

  private

  # Con la contraseña caducada solo se puede cambiarla (o cerrar sesión)
  def require_password_change
    redirect_to edit_password_expiration_path if current_user.password_expired?
  end

  def user_not_authorized
    flash[:alert] = "No tienes permiso para realizar esta acción."
    redirect_to(request.referer || root_path)
  end
end
