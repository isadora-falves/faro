# Aviso guardado para un usuario sobre un riesgo (ver RiskNotifier). A diferencia
# de los avisos calculados de Risk.notifications_for, se puede marcar como leído.
class Notification < ApplicationRecord
  belongs_to :user
  belongs_to :risk

  enum :kind, { risk_registered: 0, risk_assigned: 1 }, validate: true

  MESSAGES = { "risk_registered" => "nuevo riesgo registrado", "risk_assigned" => "nuevo riesgo asignado" }.freeze

  scope :unread, -> { where(read_at: nil) }
  scope :recent_first, -> { order(created_at: :desc) }

  def message = MESSAGES.fetch(kind)
  def read? = read_at.present?

  def mark_read!
    update!(read_at: Time.current) unless read?
  end
end
