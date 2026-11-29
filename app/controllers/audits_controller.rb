class AuditsController < ApplicationController
  def index
    versions = policy_scope(PaperTrail::Version, policy_scope_class: AuditPolicy::Scope)
    @versions = versions.reorder(created_at: :desc).limit(100)
  end
end
