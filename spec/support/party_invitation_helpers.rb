# Helpers for the "Inviter un joueur par son identifiant lisible" specs (game
# master only, nominative invitation, real-time notification of the invitee).
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - action: `POST /parties/:party_id/invitations`, parameter
#   `party_invitation[readable_id]` (e.g. "#ABC-1234"), served by a controller
#   that loads the party through PartyScoped and authorizes with
#   `PartyInvitationPolicy#create?` (game master of the very party only: a
#   player, a stranger and a player of another table get the 404 of any unknown
#   party, a visitor is sent to the sign-in page / 401);
# - success: 201 for a JSON request (redirect for HTML) with the body
#   `{ "invitation": { "id": <id>, "pseudo": ..., "readable_id": ... } }` where
#   pseudo and readable_id come from PublicAccountProjection (nothing else about
#   the invitee: no e-mail, no internal id);
# - refusal for a business reason: 422 (`unprocessable_content`) with the
#   message in the body, keys in config/locales/fr.yml:
#   `party_invitations.errors.unknown_readable_id`, `.already_member`,
#   `.self_invitation`, `.already_invited`; nothing is created;
# - notification: on success, `PartyInvitationChannel.broadcast_to(invitee,
#   payload)` with a payload `{ "event" => "party_invitation_received",
#   "invitation_id" => <id> }` (no e-mail); `PartyInvitationChannel` streams
#   `stream_for current_user` and is receive-only, like PartyGenerationChannel.
module PartyInvitationHelpers
  def invitations_path(party) = "/parties/#{party.id}/invitations"

  def gm_of(party) = create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) }

  def player_of(party) = create(:user).tap { |user| create(:party_membership, :player, party: party, user: user) }

  def sign_in_through_form(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: valid_password } }
  end

  def page_csrf_token
    get "/users/edit"
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Sends the invitation as the signed-in account (JSON), with a valid token.
  def post_invitation(party, readable_id, token: page_csrf_token)
    headers = { "ACCEPT" => "application/json" }
    headers["X-CSRF-Token"] = token if token
    post invitations_path(party), params: { party_invitation: { readable_id: readable_id } }, headers: headers
  end

  def invitations_state = PartyInvitation.order(:id).map(&:attributes)

  def message(key) = I18n.t("party_invitations.errors.#{key}", locale: :fr, raise: true)

  def response_text = Nokogiri::HTML(response.body).text.squish
end
