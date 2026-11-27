# Helpers for the "Code de partie partageable" specs (shareable party code:
# the game master generates, regenerates, revokes it; a signed-in player joins
# a party with it).
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - the code is the existing `PartyInvitation` of kind "code" (see
#   `PartyInvitation.issue_code`): one pending code per party at most;
# - game master routes, served through PartyScoped and authorized with
#   `PartyInvitationPolicy#create?` / `#revoke?` (game master of the very party
#   only; a player, a stranger and a player of another table get the 404 of an
#   unknown party; a visitor is sent to sign-in / 401; CSRF required):
#     * `POST   /parties/:party_id/code`  generates, or regenerates (the previous
#       code is revoked): 201 with the JSON body `{ "code": "<16 alphanumerics>" }`;
#     * `GET    /parties/:party_id/code`  shows the active code: 200 with the same
#       body, `{ "code": null }` when there is none;
#     * `DELETE /parties/:party_id/code`  revokes the active code: 2xx (204);
# - join route (outside the party scope, signed-in account, CSRF required):
#   `POST /parties/join` with the single body parameter `code`. The code is
#   never part of a path (no route with a code segment) nor of a query string.
#   Success: 201 for a JSON request (redirect for HTML) with the body
#   `{ "membership": { "party_id": <id>, "role": "player" } }` (no code, no
#   e-mail); entering the code again by an existing member is not an error and
#   creates nothing. Refusal: 422 (`unprocessable_content`) whose body carries
#   the single message `party_code.errors.invalid` (config/locales/fr.yml),
#   byte for byte the same for an unknown, revoked or regenerated code, a code
#   of a closed party and a code of a party that already holds 10 players;
# - rate limits (429, empty body, counters in Rails.cache, 10 requests per
#   3 minutes): on the join route per IP and per signed-in account; on
#   `POST /parties/:party_id/invitations` per signed-in account;
# - closing a party (`Party#close`) revokes its active code.
module PartyCodeHelpers
  def code_path(party) = "/parties/#{party.id}/code"

  def join_path = "/parties/join"

  def gm_of(party) = create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) }

  def player_of(party) = create(:user).tap { |user| create(:party_membership, :player, party: party, user: user) }

  def sign_in_through_form(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: valid_password } }
  end

  # Devise refuses a sign-in while an account is already signed in (it keeps
  # the current session): sign the current account out first.
  def switch_account_through_form(account)
    delete "/users/sign_out", headers: { "X-CSRF-Token" => page_csrf_token }
    sign_in_through_form(account)
  end

  def page_csrf_token
    get "/users/edit"
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  def json_headers(token) = { "ACCEPT" => "application/json", "X-CSRF-Token" => token }.compact

  # The game master's own requests on the code of a party (JSON, valid token).
  def post_code(party, token: page_csrf_token) = post(code_path(party), headers: json_headers(token))

  def delete_code(party, token: page_csrf_token) = delete(code_path(party), headers: json_headers(token))

  # The player's entry of a code (JSON, valid token), from a given IP address.
  def post_join(code, token: page_csrf_token, ip: "198.51.100.7")
    post join_path, params: { code: code }, headers: json_headers(token), env: { "REMOTE_ADDR" => ip }
  end

  def issue_code_for(party, creator)
    PartyInvitation.issue_code(party: party, creator: creator).code
  end

  def code_rows = PartyInvitation.where(kind: :code).order(:id).pluck(:id, :party_id, :state, :code)

  def pending_codes(party) = PartyInvitation.where(party: party, kind: :code, state: :pending)

  def memberships_count = PartyMembership.count

  def membership_of(party, user) = PartyMembership.find_by(party_id: party.id, user_id: user.id)

  def fill_party(party, players)
    players.times { create(:party_membership, :player, party: party, user: create(:user)) }
  end

  def close_directly(party) = Party.where(id: party.id).update_all(closed_at: Time.utc(2026, 9, 1, 8))
end
