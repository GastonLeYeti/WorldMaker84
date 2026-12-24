# Next session of a party as JSON, read again by the "Partie" tab after the
# member's answer. Read only; the party is loaded and authorized by PartyScoped
# (404 for a stranger).
class NextSessionsController < ApplicationController
  include PartyScoped
  include NextPartySession

  # GET /parties/:party_id/next_session
  def show
    render json: { session: next_party_session }
  end
end
