# Publication of the pitch of a party by its game master. Mutation over HTTP
# with CSRF; the party is loaded through the scope of PartyPolicy (404 for a
# stranger) and PartyPolicy#publish_pitch? reserves the action to the game
# master of this very party (a player gets the same 404). No parameter is read:
# the published version is always the stored draft, and there is no route to
# withdraw it (publication is final).
class PartyPitchPublicationsController < ApplicationController
  include PartyScoped

  before_action :authorize_publication

  # POST /parties/:party_id/pitch/publish
  def create
    PitchPublication.new(party).call
    respond_to do |format|
      format.json { render json: GmProjection.pitch(party) }
      format.any { redirect_to edit_party_pitch_path(party), notice: I18n.t("parties.pitch.published") }
    end
  end

  private

  def authorize_publication
    authorize party, :publish_pitch?
  end
end
