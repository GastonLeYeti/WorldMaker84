# Helpers for the "Accepter ou refuser une invitation nominative reçue" specs.
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - the invitee is not a member of the party yet, so the routes are NOT nested
#   under /parties/:party_id (PartyScoped would answer 404 to him):
#   - `GET  /invitations`             own pending nominative invitations (JSON);
#   - `POST /invitations/:id/accept`  accept one of them (JSON, CSRF);
#   - `POST /invitations/:id/decline` decline one of them (JSON, CSRF);
# - the invitation is looked up among the signed-in account's own pending
#   nominative invitations only (policy_scope + Pundit). Anything else (another
#   account's invitation, even for the game master of its party; an accepted,
#   declined or revoked one; a code invitation; an unknown id) is the same 404,
#   same body. A visitor is sent to the sign-in page (or gets 401 in JSON);
# - list: 200 `{ "invitations": [ { "id": <id>, ... } ] }`; each entry carries
#   only whitelisted keys (see ALLOWED_INVITATION_KEYS), never an e-mail, a
#   party code nor an internal account id;
# - accept: 201 `{ "membership": { "party_id": <id>, "role": "player" } }`; the
#   player PartyMembership and the "accepted" state are written in one
#   transaction; replaying the request is the 404 of an unknown invitation;
# - decline: 2xx, the invitation becomes "declined", no membership;
# - full party (already PartyMembership::MAX_PLAYERS players): 422
#   (`unprocessable_content`) `{ "error": <message> }` with the message of
#   `party_invitations.errors.party_full` in config/locales/fr.yml; the
#   invitation stays pending.
module InvitationResponseHelpers
  ALLOWED_INVITATION_KEYS = %w[id party inviter created_at].freeze
  ALLOWED_PARTY_KEYS = %w[id name].freeze
  ALLOWED_INVITER_KEYS = %w[pseudo readable_id].freeze

  def received_invitations_path = "/invitations"
  def accept_invitation_path(id) = "/invitations/#{id}/accept"
  def decline_invitation_path(id) = "/invitations/#{id}/decline"

  def json_headers(token)
    { "ACCEPT" => "application/json" }.tap { |headers| headers["X-CSRF-Token"] = token if token }
  end

  # Accepts (or declines) as the signed-in account, with a valid token by default.
  def accept_invitation(id, token: page_csrf_token, params: {})
    post accept_invitation_path(id), params: params, headers: json_headers(token)
  end

  def decline_invitation(id, token: page_csrf_token, params: {})
    post decline_invitation_path(id), params: params, headers: json_headers(token)
  end

  def list_invitations
    get received_invitations_path, headers: { "ACCEPT" => "application/json" }
  end

  def listed_invitation_ids = response.parsed_body.fetch("invitations").map { |entry| entry.fetch("id") }

  # A valid token for an anonymous session, taken from a public page.
  def visitor_csrf_token
    get "/users/sign_in"
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Status and body without the per-request CSRF token: two 404 must be identical.
  def comparable_response = [ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]

  def unknown_invitation_id = PartyInvitation.maximum(:id).to_i + 987_654

  def fill_party_with_players(party, count = PartyMembership::MAX_PLAYERS)
    count.times { create(:party_membership, :player, party: party) }
  end

  def players_of(party) = PartyMembership.where(party: party, role: PartyMembership.roles.fetch("player"))

  def state_key(pattern) = PartyInvitation.states.keys.find { |key| key.match?(pattern) }
end
