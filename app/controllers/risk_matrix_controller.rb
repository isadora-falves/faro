class RiskMatrixController < ApplicationController
  def index
    @risks = policy_scope(Risk).unarchived.includes(:asset).where.not(inherent_likelihood: nil)
  end
end
