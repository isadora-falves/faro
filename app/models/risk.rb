class Risk < ApplicationRecord
  belongs_to :organization
  belongs_to :asset
  belongs_to :vulnerability
  belongs_to :risk_owner, class_name: "User"
  belongs_to :treatment_owner, class_name: "User", optional: true
  belongs_to :acceptance_owner, class_name: "User", optional: true
  belongs_to :validated_by, class_name: "User", optional: true
  belongs_to :created_by, class_name: "User", optional: true
  belongs_to :updated_by, class_name: "User", optional: true

  has_many :risk_controls, dependent: :destroy
  has_many :unified_controls, through: :risk_controls

  enum risk_category: {
    acceso: 0, proveedores: 1, continuidad: 2, datos: 3, resiliencia: 4
  }
  enum inherent_risk_level: { low: 0, medium: 1, high: 2, critical: 3 }, _prefix: :inherent
  enum residual_risk_level: { low: 0, medium: 1, high: 2, critical: 3 }, _prefix: :residual
  enum risk_treatment_strategy: { accept: 0, mitigate: 1, avoid: 2, transfer: 3 }
  enum status: {
    identified: 0, under_assessment: 1, treatment_planned: 2, in_treatment: 3,
    pending_validation: 4, validated: 5, closed: 6, accepted: 7
  }
  enum validation_status: { not_submitted: 0, pending: 1, approved: 2, rejected: 3 }

  validates :risk_code, presence: true, uniqueness: true
  validates :title, :description, :threat, presence: true
  validates :inherent_likelihood, :inherent_impact,
            inclusion: { in: 1..5 }, presence: true
  validates :residual_likelihood, :residual_impact,
            inclusion: { in: 1..5 }, allow_nil: true
  validates :target_residual_likelihood, :target_residual_impact,
            inclusion: { in: 1..5 }, allow_nil: true

  before_validation :generate_risk_code, on: :create
  before_save :calculate_risk_levels

  has_paper_trail

  scope :overdue_treatments, lambda {
    where("treatment_deadline < ?", Date.current)
      .where.not(status: %w[closed validated accepted])
  }
  scope :upcoming_treatments, lambda { |days = 3|
    where(treatment_deadline: Date.current..(Date.current + days.days))
      .where.not(status: %w[closed validated accepted])
  }

  def self.ransackable_attributes(_auth_object = nil)
    %w[risk_code title status validation_status risk_category inherent_risk_level
       residual_risk_level treatment_deadline created_at inherent_likelihood inherent_impact]
  end

  def self.ransackable_associations(_auth_object = nil)
    %w[asset risk_owner treatment_owner]
  end

  # Notificações in-app (sino na barra de navegação) — sem tabela nova, calculado
  # na hora a partir dos mesmos dados que já alimentam overdue_treatments/validação.
  def self.notifications_for(user)
    items = []

    if user.validator? || user.admin?
      where(validation_status: :pending).find_each do |risk|
        items << { risk: risk, message: "pendiente de tu validación" }
      end
    end

    if user.treatment_owner? || user.admin? || user.risk_manager?
      scope = user.treatment_owner? ? where(treatment_owner_id: user.id) : all
      scope.overdue_treatments.find_each do |risk|
        items << { risk: risk, message: "tratamiento vencido" }
      end
      scope.upcoming_treatments.find_each do |risk|
        items << { risk: risk, message: "tratamiento vence pronto" }
      end
    end

    items.uniq { |i| [i[:risk].id, i[:message]] }
  end

  private

  def generate_risk_code
    return if risk_code.present?

    last_number = Risk.maximum(:id).to_i + 1
    self.risk_code = format("R-%03d", last_number)
  end

  def calculate_risk_levels
    RiskCalculator.new(self).apply
  end
end
