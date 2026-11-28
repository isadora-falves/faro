class RiskMatrixController < ApplicationController
  def index
    @risks = policy_scope(Risk).includes(:asset).where.not(inherent_likelihood: nil)
  end
end
