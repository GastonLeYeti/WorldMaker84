# Nominative invitation of an account, by its readable identifier, by the game
# master of the party. Mutation over HTTP with CSRF; the party is loaded through
# PartyScoped (404 for a stranger) and PartyInvitationPolicy#create? reserves
# the action to the game master of this very party. The answer shows the
# invitee through PublicAccountProjection only (never the e-mail address); the
# invitee is notified on his personal channel.
class PartyInvitationsController < ApplicationController
  include PartyScoped

  # Enumeration guard of the readable identifier: per signed-in account, the
  # same budget as the code entry. Runs after authentication, so a visitor
  # never consumes it.
  rate_limit to: DeviseRateLimited::LIMIT, within: DeviseRateLimited::PERIOD,
             by: -> { current_user&.id }, only: :create,
             store: Rails.cache, name: "party-invitations", scope: "party-invitations",
             with: -> { head :too_many_requests }

  before_action :authorize_creation

  # POST /parties/:party_id/invitations
  def create
    result = PartyInvitationCreation.new(party: party, creator: current_user,
                                         readable_id: invitation_params[:readable_id]).call
    return render_refused(result.error) unless result.success?

    notify(result.invitation)
    render_created(result.invitation)
  end

  private

  def authorize_creation
    authorize PartyInvitation.new(party: party), :create?
  end

  def invitation_params
    params.expect(party_invitation: [ :readable_id ])
  end

  def notify(invitation)
    PartyInvitationChannel.broadcast_to(
      invitation.invited_user,
      { "event" => "party_invitation_received", "invitation_id" => invitation.id }
    )
  end

  def render_created(invitation)
    respond_to do |format|
      format.json do
        body = PublicAccountProjection.call(invitation.invited_user).merge(id: invitation.id)
        render json: { invitation: body }, status: :created
      end
      format.any { redirect_to gm_party_tab_path(party), notice: I18n.t("party_invitations.success") }
    end
  end

  def render_refused(key)
    message = I18n.t("party_invitations.errors.#{key}")
    respond_to do |format|
      format.json { render json: { error: message }, status: :unprocessable_content }
      format.any { render plain: message, status: :unprocessable_content }
    end
  end
end
