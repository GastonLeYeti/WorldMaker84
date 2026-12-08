# Helpers for the "Fermer une partie" specs (MJ only, definitive, confirmed by
# the name, archived read-only).
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - state: `parties.closed_at` (datetime, NULL while the party is open, set by
#   the server to the closing time in UTC); `Party#closed?` is true when it is
#   set. The generation `status` is left as it is (a closed party keeps
#   "ready"): closing is not a fourth status;
# - action: `POST /parties/:party_id/close` with the single parameter
#   `name_confirmation` (the name typed again by the game master). Served by a
#   controller that includes PartyScoped, authorized with `PartyPolicy#close?`
#   (game master of the very party only: a player, a stranger and a player of
#   another table get the 404 of any unknown party). Success: a redirect (HTML)
#   or a 2xx (a JSON request is answered with a 2xx, the shared isolation
#   examples play it in JSON); refusal for a business reason: 422
#   (`unprocessable_content`) with the message in the body;
# - refusal messages, in config/locales/fr.yml:
#   `parties.close.errors.name_mismatch` (missing, empty or different name) and
#   `parties.close.errors.not_ready` (party not "ready", or already closed);
# - read-only lock: once a party is closed, every request other than GET/HEAD
#   routed under /parties/:party_id and served through PartyScoped is refused
#   with a 4xx before the action runs, for the game master and the players
#   alike, whatever the action does; GET requests keep working;
# - reads on Party: `Party.active_led_by(user)` (parties the user leads that
#   are not closed), `Party.archived_for(user)` (closed parties the user is a
#   member of, in any role), `Party.in_progress_for(user)` (parties the user is
#   a member of that are not closed).
module PartyClosingHelpers
  PARTY_NAME = "Les Brumes d'Ys".freeze

  def ready_party(name: PARTY_NAME) = create(:party, :ready, name: name)

  def gm_of(party) = create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) }

  def player_of(party) = create(:user).tap { |user| create(:party_membership, :player, party: party, user: user) }

  def close_path(party) = "/parties/#{party.id}/close"

  # Closes a party like the server does (never through a request).
  def close_directly(party, at: Time.utc(2026, 9, 1, 8, 0, 0))
    Party.where(id: party.id).update_all(closed_at: at)
    party.reload
  end

  def closed_at_of(party) = Party.where(id: party.id).pick(:closed_at)

  def closed_count = Party.where.not(closed_at: nil).count

  def status_of(party) = Party.where(id: party.id).pick(:status)

  def sign_in_through_form(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: valid_password } }
  end

  def page_csrf_token
    get "/users/edit"
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Posts the closing request as the signed-in account, with a valid token.
  def post_close(party, params = {})
    post close_path(party), params: params, headers: { "X-CSRF-Token" => page_csrf_token }
  end

  # Text of the response, entities decoded (apostrophes, accents).
  def response_text = Nokogiri::HTML(response.body).text.squish

  def message(key) = I18n.t("parties.close.errors.#{key}", locale: :fr)
end
