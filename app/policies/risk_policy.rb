# Autorização dos riscos. O enunciado distingue "filtrado simples" de
# "restrição efetiva de acesso" — por isso o Scope abaixo restringe de fato
# quais registros cada papel consegue LER, e update?/validate? restringem
# quais ações cada papel pode EXECUTAR, mesmo chamando o controller direto.
class RiskPolicy < ApplicationPolicy
  # Estados que el responsable de tratamiento puede manejar. Validar, cerrar o
  # aceptar no le corresponde, y a validación se envía con su propia acción.
  TREATMENT_STATUSES = %w[identified under_assessment treatment_planned in_treatment].freeze

  def index?
    true
  end

  def show?
    management? || user.viewer? || owns_risk? || owns_treatment? || can_see_as_validator?
  end

  def create?
    management?
  end

  def update?
    return true if management?
    return true if user.treatment_owner? && record.treatment_owner_id == user.id
    return true if user.validator? && record.pending? && independent?

    false
  end

  def destroy?
    management?
  end

  # Ação específica: aprovar/rejeitar a validação de um tratamento.
  # Só o papel validator (ou admin, como exceção de superusuário) pode.
  def validate?
    (user.admin? || (user.validator? && record.pending?)) && independent?
  end

  # Segregación de funciones: quien podría validar este riesgo pendiente,
  # pero no debe por ser su responsable (del riesgo o del tratamiento).
  def blocked_by_segregation?
    (user.admin? || user.validator?) && record.pending? && !independent?
  end

  # Enviar a validación: gestión o el responsable de tratamiento del riesgo,
  # solo si aún no se ha enviado o si fue rechazado.
  def submit_validation?
    (management? || (user.treatment_owner? && owns_treatment?)) &&
      (record.not_submitted? || record.rejected?)
  end

  # Valores de status que este usuario puede asignar a mano a este riesgo.
  # «Validado» nunca: solo lo pone la decisión de validación, con su firma.
  def assignable_statuses
    return Risk.statuses.keys - %w[validated] if management?
    return [] unless user.treatment_owner? && owns_treatment?

    TREATMENT_STATUSES.include?(record.status) ? TREATMENT_STATUSES : []
  end

  # Quais campos cada papel pode alterar — usado pelo controller nos strong params.
  # Reflete a divisão de abas do formulário descrita no plano técnico: a aba
  # "Validación" é exclusiva de validator (admin tem acesso como exceção de
  # superusuário; risk_manager NÃO edita validação, só o resto do formulário).
  def permitted_attributes
    return full_attributes if user.admin? && independent?
    return full_attributes - validation_attributes if user.admin?
    return full_attributes - validation_attributes if user.risk_manager?

    if user.treatment_owner? && record.treatment_owner_id == user.id
      %i[risk_treatment_strategy treatment_actions treatment_deadline acceptance_owner_id status]
    elsif user.validator? && record.pending? && independent?
      validation_attributes + %i[residual_likelihood residual_impact residual_rationale]
    else
      []
    end
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.all if user.admin? || user.risk_manager? || user.viewer?

      if user.treatment_owner?
        scope.where(treatment_owner_id: user.id).or(scope.where(risk_owner_id: user.id))
      elsif user.validator?
        scope.where.not(validation_status: :not_submitted)
             .or(scope.where(validated_by_id: user.id))
             .or(scope.where(risk_owner_id: user.id))
      else
        scope.none
      end
    end
  end

  private

  def management?
    user.admin? || user.risk_manager?
  end

  def owns_risk?
    record.risk_owner_id == user.id
  end

  def owns_treatment?
    record.treatment_owner_id == user.id
  end

  def independent?
    !owns_risk? && !owns_treatment?
  end

  def can_see_as_validator?
    user.validator? && (record.validation_status != "not_submitted" || record.validated_by_id == user.id)
  end

  def full_attributes
    %i[
      asset_id risk_category threat_id threat_scenario vulnerability_id title description risk_owner_id
      inherent_likelihood inherent_impact inherent_rationale
      residual_likelihood residual_impact residual_rationale
      risk_treatment_strategy treatment_actions treatment_owner_id treatment_deadline
      acceptance_owner_id target_residual_likelihood target_residual_impact
      status last_review_date next_review_date
    ] + validation_attributes
  end

  def validation_attributes
    %i[validation_status validation_evidence]
  end
end
