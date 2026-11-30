class AuditsController < ApplicationController
  def index
    authorize :audit
    lookup = AuditDescription::Lookup.new
    @entries = PaperTrail::Version.reorder(created_at: :desc).limit(100)
                                  .map { |version| AuditDescription.new(version, lookup) }
                                  .reject(&:technical_only?)
  end
end
