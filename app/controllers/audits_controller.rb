class AuditsController < ApplicationController
  def index
    authorize :audit
    @versions = PaperTrail::Version.reorder(created_at: :desc).limit(100)
  end
end
