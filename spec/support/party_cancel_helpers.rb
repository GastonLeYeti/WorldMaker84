# Helpers for the "Annuler une partie en cours de génération" specs (game
# master only, the party disappears without leaving a trace).
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - action: `POST /parties/:party_id/cancel`, no parameter, served by a
#   controller that includes PartyScoped and authorized with
#   `PartyPolicy#cancel?` (game master of the very party only: a player, a
#   stranger and a player of another table get the 404 of any unknown party).
#   Success: a redirect (HTML) or a 2xx (a JSON request is answered with a 2xx,
#   the shared isolation examples play it in JSON); refusal for a business
#   reason: 422 (`unprocessable_content`) with the message in the body;
# - refusal message, in config/locales/fr.yml:
#   `parties.cancel.errors.not_generating` (party "prête" or "échec");
# - effect: the party and its memberships are deleted from the database (no
#   archive, no flag), the accounts and every other party stay as they were;
# - a generation job already enqueued for the cancelled party ends without
#   error, creates nothing and notifies nobody (the guard of PartyGenerationJob).
module PartyCancelHelpers
  def cancel_path(party) = "/parties/#{party.id}/cancel"

  def gm_of(party) = create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) }

  def player_of(party) = create(:user).tap { |user| create(:party_membership, :player, party: party, user: user) }

  # Everything a cancellation may touch, read from the database.
  def stored_state
    { parties: Party.order(:id).map(&:attributes), memberships: PartyMembership.order(:id).map(&:attributes),
      users: User.order(:id).pluck(:id, :email, :pseudo) }
  end

  def party_exists?(party) = Party.exists?(party.id)

  def memberships_of(party) = PartyMembership.where(party_id: party.id)

  def sign_in_through_form(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: valid_password } }
  end

  def page_csrf_token
    get "/users/edit"
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Sends the cancellation as the signed-in account, with a valid token.
  def post_cancel(party)
    post cancel_path(party), headers: { "X-CSRF-Token" => page_csrf_token }
  end

  def response_text = Nokogiri::HTML(response.body).text.squish

  def message = I18n.t("parties.cancel.errors.not_generating", locale: :fr)
end
