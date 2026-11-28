class AuditsController < ApplicationController
  def index
    @versions = PaperTrail::Version.reorder(created_at: :desc).limit(100)
  end
end
