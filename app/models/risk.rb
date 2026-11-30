class Risk < ApplicationRecord
  belongs_to :organization
  belongs_to :asset
  belongs_to :vulnerability
  belongs_to :threat
  belongs_to :risk_owner, class_name: "User"
  belongs_to :treatment_owner, class_name: "User", optional: true
  belongs_to :acceptance_owner, class_name: "User", optional: true
  belongs_to :validated_by, class_name: "User", optional: true
  belongs_to :created_by, class_name: "User", optional: true
  belongs_to :updated_by, class_name: "User", optional: true
  belongs_to :archived_by, class_name: "User", optional: true

  has_many :risk_controls, dependent: :destroy
  has_many :unified_controls, through: :risk_controls
  has_many :notifications, dependent: :delete_all

  # Los enums que llegan de formularios validan el valor: uno desconocido da un
  # error de validación en lugar de un ArgumentError (500)
  enum :risk_category, {
    acceso: 0, proveedores: 1, continuidad: 2, datos: 3, resiliencia: 4
  }, validate: true
  enum inherent_risk_level: { low: 0, medium: 1, high: 2, critical: 3 }, _prefix: :inherent
  enum residual_risk_level: { low: 0, medium: 1, high: 2, critical: 3 }, _prefix: :residual
  enum :risk_treatment_strategy, { accept: 0, mitigate: 1, avoid: 2, transfer: 3 }, validate: { allow_nil: true }
  enum :status, {
    identified: 0, under_assessment: 1, treatment_planned: 2, in_treatment: 3,
    pending_validation: 4, validated: 5, closed: 6, accepted: 7
  }, validate: true
  enum :validation_status, { not_submitted: 0, pending: 1, approved: 2, rejected: 3 }, validate: true

  # Periodicidad de revisión según el nivel residual (docs/metodologia-riesgo.md, §7)
  # Cambiar cualquiera de estos campos es una nueva evaluación del riesgo
  EVALUATION_FIELDS = %w[inherent_likelihood inherent_impact residual_likelihood residual_impact].freeze

  REVIEW_INTERVALS = { "critical" => 1.month, "high" => 3.months, "medium" => 6.months, "low" => 12.months }.freeze

  validates :risk_code, presence: true, uniqueness: true
  validates :title, :description, presence: true
  validates :inherent_likelihood, :inherent_impact,
            inclusion: { in: 1..5 }, presence: true
  validates :residual_likelihood, :residual_impact,
            inclusion: { in: 1..5 }, allow_nil: true
  validates :target_residual_likelihood, :target_residual_impact,
            inclusion: { in: 1..5 }, allow_nil: true
  validate :evidence_required_for_decision
  validates :archive_reason, presence: true, if: :archived?

  before_validation :generate_risk_code, on: :create
  before_save :calculate_risk_levels
  before_save :schedule_review_on_evaluation

  has_paper_trail

  # Archivados: fuera de lista, panel, matriz y avisos, pero conservados
  scope :unarchived, -> { where(archived_at: nil) }
  scope :archived, -> { where.not(archived_at: nil) }

  # Riesgos de los que el usuario no es responsable (segregación de funciones)
  scope :not_involving, lambda { |user|
    where.not(id: Risk.where(risk_owner_id: user.id).or(Risk.where(treatment_owner_id: user.id)).select(:id))
  }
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
       residual_risk_level treatment_deadline created_at inherent_likelihood inherent_impact
       residual_likelihood residual_impact]
  end

  def self.ransackable_associations(_auth_object = nil)
    %w[asset risk_owner treatment_owner]
  end

  # Notificações in-app (sino na barra de navegação) — sem tabela nova, calculado
  # na hora a partir dos mesmos dados que já alimentam overdue_treatments/validação.
  def self.notifications_for(user)
    items = []

    if user.validator? || user.admin?
      unarchived.where(validation_status: :pending).not_involving(user).find_each do |risk|
        items << { risk: risk, message: "pendiente de tu validación" }
      end
    end

    if user.treatment_owner? || user.admin? || user.risk_manager?
      scope = user.treatment_owner? ? unarchived.where(treatment_owner_id: user.id) : unarchived
      scope.overdue_treatments.find_each do |risk|
        items << { risk: risk, message: "tratamiento vencido" }
      end
      scope.upcoming_treatments.find_each do |risk|
        items << { risk: risk, message: "tratamiento vence pronto" }
      end
    end

    items.uniq { |i| [i[:risk].id, i[:message]] }
  end

  # La firma la pone siempre el servidor: quién decide, cuándo, el estado que
  # corresponde y las fechas de revisión. Sin decisión no queda firma.
  def apply_validation_decision(user)
    if validation_decided?
      self.validated_by = user
      self.validated_at = Time.current
      self.status = approved? ? :validated : :in_treatment
      schedule_review(validated_at.to_date)
    else
      self.validated_by = nil
      self.validated_at = nil
    end
  end

  def archived? = archived_at.present?

  def archive(user, reason)
    update(archived_at: Time.current, archived_by: user, archive_reason: reason.to_s.strip.presence, updated_by: user)
  end

  def unarchive(user)
    update(archived_at: nil, archived_by: nil, archive_reason: nil, updated_by: user)
  end

  # Recalcula última y próxima revisión con la evaluación actual (lo usa db:seed
  # para que una base ya poblada también quede coherente)
  def reschedule_review(date = Date.current)
    schedule_review(date)
  end

  private

  def validation_decided?
    approved? || rejected?
  end

  # Usa el nivel residual; si aún no se ha evaluado, el inherente
  def schedule_review(date)
    RiskCalculator.new(self).apply
    level = residual_risk_level || inherent_risk_level
    self.last_review_date = date
    self.next_review_date = date + REVIEW_INTERVALS.fetch(level)
  end

  # Cada evaluación fija la revisión, salvo que la misma operación ya fije las
  # fechas (la validación, o datos cargados con su fecha real)
  def schedule_review_on_evaluation
    return if will_save_change_to_last_review_date? || will_save_change_to_next_review_date?
    return unless new_record? || EVALUATION_FIELDS.any? { |field| will_save_change_to_attribute?(field) }

    schedule_review(Date.current)
  end

  def evidence_required_for_decision
    return unless validation_status_changed? && validation_decided? && validation_evidence.blank?

    errors.add(:base, "La evidencia de validación es obligatoria para aprobar o rechazar.")
  end

  def generate_risk_code
    return if risk_code.present?

    last_number = Risk.maximum(:id).to_i + 1
    self.risk_code = format("R-%03d", last_number)
  end

  def calculate_risk_levels
    RiskCalculator.new(self).apply
  end
end
