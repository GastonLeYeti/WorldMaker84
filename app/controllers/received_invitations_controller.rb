# Nominative invitations received by the signed-in account: list, accept,
# decline. Outside the party scope (the invitee is not a member yet). The
# invitation is searched among the account's own pending nominative invitations
# only: anything else (another account's, answered, revoked, unknown) is the
# same 404. Accounts are shown through PublicAccountProjection, never an e-mail.
class ReceivedInvitationsController < ApplicationController
  include JoinPartyScreen

  before_action :load_invitation, only: %i[accept decline]

  # GET /invitations
  def index
    invitations = received_scope.includes(:party, :creator).order(:created_at, :id)
    render json: { invitations: invitations.map { |invitation| entry_for(invitation) } }
  end

  # POST /invitations/:id/accept
  def accept
    authorize @invitation
    result = PartyInvitationResponse.new(invitation: @invitation).accept
    return render_refusal(result.error) unless result.success?

    respond_to do |format|
      format.json do
        render json: { membership: { party_id: result.membership.party_id, role: result.membership.role } },
               status: :created
      end
      format.html { redirect_to new_character_path(result.membership.party_id), notice: I18n.t("received_invitations.accepted") }
    end
  end

  # POST /invitations/:id/decline
  def decline
    authorize @invitation
    result = PartyInvitationResponse.new(invitation: @invitation).decline
    return render_not_found unless result.success?

    respond_to do |format|
      format.json { head :no_content }
      format.html { redirect_to SCREEN_PATH, flash: { answer: I18n.t("received_invitations.declined") } }
    end
  end

  private

  def load_invitation
    @invitation = received_scope.find(params[:id])
  end

  def entry_for(invitation)
    {
      id: invitation.id,
      party: { id: invitation.party.id, name: invitation.party.name },
      inviter: PublicAccountProjection.call(invitation.creator),
      created_at: invitation.created_at
    }
  end

  def render_refusal(reason)
    return render_not_found if reason == :not_pending

    message = I18n.t("party_invitations.errors.#{reason}")
    respond_to do |format|
      format.json { render json: { error: message }, status: :unprocessable_content }
      format.html { render_join_screen(status: :unprocessable_content, refusals: { @invitation.id => message }) }
    end
  end
end
