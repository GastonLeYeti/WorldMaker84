# Planning page of the signed-in account, outside any party: it only mounts the
# React island, which reads its data from GET /planning/sessions (the server
# read of the Planning). No resource is loaded here, so nothing to authorize.
class PlanningsController < ApplicationController
  PATH = "/planning".freeze

  skip_after_action :verify_authorized

  # GET /planning
  def show
    @labels = I18n.t("plannings.show.labels").to_h
  end
end
