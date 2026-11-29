class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable,
         :recoverable, :rememberable, :validatable

  belongs_to :organization, optional: true

  enum role: {
    admin: 0,
    risk_manager: 1,
    treatment_owner: 2,
    validator: 3,
    viewer: 4
  }

  validates :name, presence: true

  scope :active, -> { where(active: true) }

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
end
