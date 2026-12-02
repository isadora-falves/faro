class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :rememberable, :trackable and :omniauthable
  # Sin :rememberable: una sesión «recordada» no caducaría por inactividad
  devise :database_authenticatable,
         :recoverable, :validatable, :lockable, :timeoutable

  belongs_to :organization, optional: true
  has_many :notifications, dependent: :delete_all

  enum :role, {
    admin: 0,
    risk_manager: 1,
    treatment_owner: 2,
    validator: 3,
    viewer: 4
  }, validate: true

  validates :name, presence: true
  validates :password, format: {
    with: /\A(?=.*[a-z])(?=.*[A-Z])(?=.*[^A-Za-z0-9]).+\z/,
    message: "debe incluir al menos una mayúscula, una minúscula y un carácter especial."
  }, if: -> { password.present? }
  validate :password_differs_from_current, if: -> { persisted? && password.present? && encrypted_password_changed? }

  before_save :track_password_change, if: :will_save_change_to_encrypted_password?

  scope :active, -> { where(active: true) }

  # La contraseña caduca pasado el plazo configurado desde el último cambio
  def password_expired?
    password_changed_at.nil? || password_changed_at <= Rails.configuration.x.password_expires_after.ago
  end

  # Devise lo consulta al iniciar sesión y en cada petición autenticada
  def active_for_authentication?
    super && active?
  end

  def self.ransackable_attributes(_auth_object = nil)
    %w[name role]
  end

  # Agrupamento usado pelo dashboard de 3 regras de acesso (ver plano técnico)
  def access_tier
    case role
    when "admin", "risk_manager", "viewer"
      "gestion"
    when "treatment_owner"
      "tratamiento"
    when "validator"
      "validacion"
    end
  end

  private

  def track_password_change
    self.password_changed_at = Time.current
  end

  def password_differs_from_current
    return unless Devise::Encryptor.compare(self.class, encrypted_password_was, password)

    errors.add(:base, "La nueva contraseña debe ser distinta de la actual.")
  end
end
