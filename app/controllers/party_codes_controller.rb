# Shareable code of a party, managed and read by its game master only.
# Mutation over HTTP with CSRF; the party is loaded through PartyScoped (404 for
# a stranger) and PartyInvitationPolicy reserves each action to the game master
# of this very party. The code is shown in these answers and nowhere else.
class PartyCodesController < ApplicationController
  include PartyScoped

  before_action :authorize_code

  # GET /parties/:party_id/code
  def show
    render json: { code: PartyInvitation.active_code_of(party)&.code }
  end

  # POST /parties/:party_id/code: generates the code, or regenerates it (the
  # previous one is revoked).
  def create
    invitation = PartyInvitation.issue_code(party: party, creator: current_user)
    render json: { code: invitation.code }, status: :created
  end

  # DELETE /parties/:party_id/code
  def destroy
    PartyInvitation.revoke_pending_codes(party)
    head :no_content
  end

  private

  def authorize_code
    authorize PartyInvitation.new(party: party), action_name == "destroy" ? :revoke? : :create?
  end
end
