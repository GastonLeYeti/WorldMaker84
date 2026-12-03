# Definitive deletion of a failed party, by its game master. Mutation over
# HTTP with CSRF; the party is loaded through the scope of PartyPolicy (404 for
# a stranger) and PartyPolicy#delete_failed? reserves the action to its game
# master. That the party is "failed" is decided on the server only.
class PartyDeletionsController < ApplicationController
  include PartyScoped

  before_action :authorize_deletion

  # POST /parties/:party_id/delete
  def create
    return refuse unless PartyDeletion.new(party).call

    render_deleted
  end

  private

  def authorize_deletion
    authorize party, :delete_failed?
  end

  def refuse
    message = I18n.t("parties.delete.errors.not_failed")
    respond_to do |format|
      format.json { render json: { error: message }, status: :unprocessable_content }
      format.any { render plain: message, status: :unprocessable_content }
    end
  end

  def render_deleted
    respond_to do |format|
      format.json { head :no_content }
      format.any { redirect_to DashboardController::PATH, notice: I18n.t("parties.delete.success") }
    end
  end
end
