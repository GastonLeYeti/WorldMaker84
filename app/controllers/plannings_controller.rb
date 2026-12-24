# Planning page of the signed-in account, outside any party: it only mounts the
# React island, which reads its data from GET /planning/sessions (the server
# read of the Planning). No resource is loaded here, so nothing to authorize.
# The texts of the cancellation popup are given only to an account that leads a
# party: nothing about cancelling is ever sent to a mere player.
class PlanningsController < ApplicationController
  PATH = "/planning".freeze

  skip_after_action :verify_authorized

  # GET /planning
  def show
    @island_props = { labels: I18n.t("plannings.show.labels").to_h, profilePath: profile_path }
    @island_props[:gmLabels] = I18n.t("plannings.show.gm_labels").to_h if leads_a_party?
  end

  private

  def leads_a_party? = PartyMembership.gm.exists?(user_id: current_user.id)
end
