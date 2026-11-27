# Pitch of a party: free text of its game master, editable after creation.
# Mutation over HTTP with CSRF; the party is loaded through the scope of
# PartyPolicy (404 for a stranger) and PartyPolicy#update? reserves both the
# page and the update to the game master of this very party (a player gets the
# same 404). Only the pitch is permitted: the status, the Bible and every other
# attribute never come from the request. Saving the pitch never starts a
# generation: regenerating the Bible is an explicit, separate action.
class PartyPitchesController < PartyShellController
  shell_tab :party

  before_action :authorize_pitch_update

  # GET /parties/:party_id/pitch/edit
  def edit; end

  # PATCH /parties/:party_id/pitch
  def update
    if party.update(pitch_params)
      render_saved
    else
      render_refused
    end
  end

  private

  def authorize_pitch_update
    authorize party, :update?
  end

  def pitch_params
    params.expect(party: [ :pitch ])
  end

  # The page lives in the content frame of the party shell: Turbo keeps only
  # that frame, so the edit page renders the confirmation itself, inside it.
  def render_saved
    respond_to do |format|
      format.json { head :no_content }
      format.any { redirect_to edit_party_pitch_path(party), notice: I18n.t("parties.pitch.success") }
    end
  end

  # The stored pitch is kept; the page shows the typed text again with the
  # validation message of the pitch (or of the party, should another rule fail).
  def render_refused
    message = party.errors.messages_for(:pitch).to_sentence.presence || party.errors.full_messages.to_sentence
    respond_to do |format|
      format.json { render json: { error: message }, status: :unprocessable_content }
      format.any do
        @error = message
        render :edit, status: :unprocessable_content
      end
    end
  end
end
