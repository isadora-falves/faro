# Calcula o nível de criticidade (baixo/médio/alto/crítico) a partir dos limiares
# parametrizáveis por organização (RiskMethodologyParam), e sugere valores de
# probabilidade/impacto residual com base nos controles já implementados —
# a sugestão só preenche o formulário; o valor salvo é sempre o que o usuário confirma.
#
# Regra de redução (documentada em docs/metodologia-riesgo.md e na memória técnica):
# usa-se a MAIOR efetividade entre os controles associados com status "implemented"
# (controles "planned" ainda não reduzem nada — reforça por que reavaliar após o
# tratamento muda o resultado). Controles preventivos/detectivos reduzem a
# PROBABILIDADE; controles corretivos/de recuperação reduzem o IMPACTO.
class RiskCalculator
  EFFECTIVENESS_REDUCTION = { "high" => 2, "medium" => 1, "low" => 0, "none" => 0 }.freeze
  PREVENTIVE_DETECTIVE = %w[preventive detective].freeze
  CORRECTIVE_RECOVERY = %w[corrective recovery].freeze

  def initialize(risk)
    @risk = risk
  end

  # Chamado no before_save do Risk — define os níveis a partir dos valores atuais.
  # O score (likelihood * impact) é uma coluna gerada pelo Postgres, não é calculado aqui.
  def apply
    @risk.inherent_risk_level = level_for(@risk.inherent_likelihood, @risk.inherent_impact)

    return unless @risk.residual_likelihood.present? && @risk.residual_impact.present?

    @risk.residual_risk_level = level_for(@risk.residual_likelihood, @risk.residual_impact)
  end

  # Sugestão para pré-preencher "Probabilidad residual" / "Impacto residual" na
  # aba Evaluación residual do formulário. O usuário sempre pode sobrescrever.
  def suggested_residual
    implemented = @risk.risk_controls.status_implemented.includes(:unified_control)

    if implemented.empty?
      return { likelihood: @risk.inherent_likelihood, impact: @risk.inherent_impact }
    end

    reduction_likelihood = 0
    reduction_impact = 0

    implemented.each do |risk_control|
      reduction = EFFECTIVENESS_REDUCTION.fetch(risk_control.effectiveness, 0)
      control_type = risk_control.unified_control.control_type

      if PREVENTIVE_DETECTIVE.include?(control_type)
        reduction_likelihood = [reduction_likelihood, reduction].max
      elsif CORRECTIVE_RECOVERY.include?(control_type)
        reduction_impact = [reduction_impact, reduction].max
      end
    end

    {
      likelihood: [@risk.inherent_likelihood - reduction_likelihood, 1].max,
      impact: [@risk.inherent_impact - reduction_impact, 1].max
    }
  end

  private

  def level_for(likelihood, impact)
    return nil unless likelihood && impact

    score = likelihood * impact
    thresholds.each do |level, range|
      lo, hi = range
      return level if score.between?(lo, hi)
    end
    nil
  end

  def thresholds
    param = RiskMethodologyParam.find_by(organization_id: @risk.organization_id, name: "default")
    param&.thresholds || RiskMethodologyParam::DEFAULT_THRESHOLDS
  end
end
