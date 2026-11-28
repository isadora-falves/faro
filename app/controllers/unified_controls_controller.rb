class UnifiedControlsController < ApplicationController
  def index
    @controls = UnifiedControl.includes(framework_requirements: :framework)
                               .left_joins(:risk_controls)
                               .select("unified_controls.*, COUNT(DISTINCT risk_controls.risk_id) AS risks_count")
                               .group("unified_controls.id")
                               .order(:code)

    @crosswalks = RequirementCrosswalk.includes(
      requirement_a: :framework, requirement_b: :framework
    ).order(:id)
  end
end
