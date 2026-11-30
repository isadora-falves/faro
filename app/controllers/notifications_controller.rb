class NotificationsController < ApplicationController
  include Pagy::Method

  # Historial completo, más reciente primero; nunca se borra nada
  def index
    Pagy::I18n.locale = "es" # textos de la navegación entre páginas
    @pagy, @notifications = pagy(:offset, visible_notifications.includes(:risk).recent_first, limit: 25)
  end

  # Marca como vista y abre el riesgo. PATCH y no un enlace: Turbo precarga los
  # enlaces al pasar el ratón y los marcaría como leídos sin abrirlos.
  def read
    notification = current_user.notifications.find(params[:id])
    notification.mark_read!

    if policy(notification.risk).show?
      redirect_to risk_path(notification.risk)
    else
      redirect_to root_path, alert: "Ya no tienes acceso a ese riesgo."
    end
  end

  def read_all
    current_user.notifications.unread.update_all(read_at: Time.current) # rubocop:disable Rails/SkipsModelValidations
    redirect_back fallback_location: root_path, notice: "Notificaciones marcadas como leídas."
  end
end
