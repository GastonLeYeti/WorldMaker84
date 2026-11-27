# Definitive closing of a party by its game master. Mutation over HTTP with
# CSRF; the party is loaded through the scope of PartyPolicy (404 for a
# stranger) and PartyPolicy#close? reserves the action to its game master.
# The name typed again is checked here, on the server; the status and the
# closing date never come from the request.
class PartyClosingsController < ApplicationController
  include PartyScoped

  # This action answers a request on a possibly closed party itself: "already
  # closed" is a business refusal (422 with its message), not a bare lock.
  skip_before_action :refuse_mutation_on_closed_party

  before_action :authorize_closing

  # POST /parties/:party_id/close
  def create
    return refuse(:not_ready) unless party.ready? && !party.closed?
    return refuse(:name_mismatch) unless name_confirmed?
    return refuse(:not_ready) unless party.close

    render_closed
  end

  private

  def authorize_closing
    authorize party, :close?
  end

  # Exact, case-sensitive match; anything but a string (list, hash) never matches.
  def name_confirmed?
    typed = params[:name_confirmation]
    typed.is_a?(String) && typed == party.name
  end

  def refuse(key)
    message = I18n.t("parties.close.errors.#{key}")
    respond_to do |format|
      format.json { render json: { error: message }, status: :unprocessable_content }
      format.any { render plain: message, status: :unprocessable_content }
    end
  end

  def render_closed
    respond_to do |format|
      format.json { render json: { closed_at: party.closed_at.utc.iso8601 } }
      format.any { redirect_to DashboardController::PATH, notice: I18n.t("parties.close.success") }
    end
  end
end
