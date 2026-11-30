class UnifiedControlsController < ApplicationController
  RELATIONSHIPS = %w[duplicate complementary specific].freeze

  def index
    @catalog = NormativeCatalog.new
    @relationship = params[:relacion].presence_in(RELATIONSHIPS)&.to_sym
    @crosswalks = @catalog.crosswalks
                          .select { |c| @relationship.nil? || c.relationship == @relationship }
                          .sort_by { |c| @catalog.natural_key(c.requirement_a.code) }
    @risk_counts = RiskControl.where(risk_id: Risk.unarchived.select(:id)).group(:unified_control_id).distinct.count(:risk_id)
  end
end
