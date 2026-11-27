# Helpers for the "Pitch d'une partie" specs (free text of the game master,
# editable after creation, no automatic regeneration).
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - data: `parties.pitch` (text, NULL or empty accepted), `Party#pitch`;
#   `Party::PITCH_MAX_LENGTH` is the technical bound (in characters, at least
#   5000: it is a wide technical limit, not a functional one); a longer pitch
#   makes the party invalid, a pitch of exactly the bound is valid;
# - action: `PATCH /parties/:party_id/pitch` with the single parameter
#   `party[pitch]`, served by a controller that includes PartyScoped and
#   authorized with `PartyPolicy#update?` (game master of the very party only;
#   a player, a stranger and a player of another table get the 404 of any
#   unknown party). Success: a redirect (HTML) or a 2xx (JSON request: the
#   shared isolation examples play it in JSON); refusal for a business reason
#   (bound exceeded): 422 (`unprocessable_content`) with the message in the
#   body, the previous pitch kept;
# - refusal message, in config/locales/fr.yml: `parties.pitch.errors.too_long`;
# - read: `GET /parties/:party_id/pitch/edit` (HTML, game master only) renders
#   a form whose textarea `party[pitch]` holds the current pitch, escaped.
#   Where the screen is reached from is the developer's choice (not tested);
# - the status, the Bible and every other attribute of the party are never
#   written by this action (no whitelist entry other than `pitch`), and no
#   generation is enqueued or run.
module PartyPitchHelpers
  PITCH = "Un village isolé".freeze

  def ready_party(pitch: PITCH) = create(:party, :ready, name: "Les Brumes d'Ys").tap { |party| set_pitch(party, pitch) }

  # Writes the pitch like the server would, bypassing every request.
  def set_pitch(party, value)
    Party.where(id: party.id).update_all(pitch: value)
    party.reload
  end

  def pitch_of(party) = Party.where(id: party.id).pick(:pitch)

  # Every stored attribute of the party but the pitch and its timestamp: the
  # status, the Bible (whatever its representation) and the universe among them.
  def untouched_attributes(party) = Party.find(party.id).attributes.except("pitch", "updated_at")

  def gm_of(party) = create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) }

  def player_of(party) = create(:user).tap { |user| create(:party_membership, :player, party: party, user: user) }

  def pitch_path(party) = "/parties/#{party.id}/pitch"

  def sign_in_through_form(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: valid_password } }
  end

  def page_csrf_token
    get "/users/edit"
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Sends the pitch update as the signed-in account, with a valid token.
  def patch_pitch(party, params)
    patch pitch_path(party), params: params, headers: { "X-CSRF-Token" => page_csrf_token }
  end

  def response_text = Nokogiri::HTML(response.body).text.squish

  def message = I18n.t("parties.pitch.errors.too_long", locale: :fr)
end
