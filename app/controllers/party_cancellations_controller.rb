# Cancellation of a party still being generated, by its game master. Mutation
# over HTTP with CSRF; the party is loaded through the scope of PartyPolicy
# (404 for a stranger) and PartyPolicy#cancel? reserves the action to its game
# master. That the party is still "generating" is decided on the server only.
class PartyCancellationsController < ApplicationController
  include PartyScoped

  before_action :authorize_cancellation

  # POST /parties/:party_id/cancel
  def create
    return refuse unless PartyCancellation.new(party).call

    render_cancelled
  end

  private

  def authorize_cancellation
    authorize party, :cancel?
  end

  def refuse
    message = I18n.t("parties.cancel.errors.not_generating")
    respond_to do |format|
      format.json { render json: { error: message }, status: :unprocessable_content }
      format.any { render plain: message, status: :unprocessable_content }
    end
  end

  def render_cancelled
    respond_to do |format|
      format.json do
        flash[:notice] = I18n.t("parties.cancel.success")
        head :no_content
      end
      format.any { redirect_to DashboardController::PATH, notice: I18n.t("parties.cancel.success") }
    end
  end
end
