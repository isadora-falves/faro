# Crea las notificaciones de riesgos nuevos y de asignaciones. Se llama desde el
# controlador (no desde callbacks del modelo) para conocer quién hizo la acción
# y para que db:seed no genere avisos.
class RiskNotifier
  # Responsable del riesgo (y de tratamiento, si ya viene): «asignado».
  # Gestores de riesgos y admins activos: «registrado». Nunca quien lo creó.
  def self.risk_created(risk, by:)
    recipients = User.active.where(role: %i[risk_manager admin]).index_with { :risk_registered }
    [risk.risk_owner, risk.treatment_owner].compact.each { |user| recipients[user] = :risk_assigned }

    recipients.each { |user, kind| notify(user, risk, kind, by) }
  end

  def self.risk_assigned(risk, user, by:)
    notify(user, risk, :risk_assigned, by) if user
  end

  def self.notify(user, risk, kind, by)
    return if risk.archived?
    return if user == by || !user.active?
    return unless RiskPolicy.new(user, risk).show? # nadie recibe un enlace que no puede abrir
    return if Notification.unread.exists?(user: user, risk: risk, kind: kind)

    Notification.create!(user: user, risk: risk, kind: kind)
  end
  private_class_method :notify
end
