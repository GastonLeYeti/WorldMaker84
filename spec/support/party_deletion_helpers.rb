# Helpers for the "Supprimer une partie en échec" specs (game master only,
# failed parties only, definitive deletion without archive).
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - action: `POST /parties/:party_id/delete`, no parameter, served by a
#   controller that includes PartyScoped and authorized with
#   `PartyPolicy#delete_failed?` (game master of the very party only: a player,
#   a stranger and a player of another table get the 404 of any unknown party).
#   Success: a redirect (HTML) or a 2xx (the shared isolation examples play it
#   in JSON); refusal for a business reason (party not "échec"): 422
#   (`unprocessable_content`) with the message in the body;
# - refusal message, in config/locales/fr.yml:
#   `parties.delete.errors.not_failed` (party "prête" or "en génération");
# - effect: the party and everything that belongs to it (its memberships, its
#   TV links) are deleted from the database (no archive, no flag); the
#   accounts and every other party stay as they were.
module PartyDeletionHelpers
  def delete_path(party) = "/parties/#{party.id}/delete"

  def gm_of(party) = create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) }

  def player_of(party) = create(:user).tap { |user| create(:party_membership, :player, party: party, user: user) }

  # A TV link, data that belongs to the party and must disappear with it.
  def tv_link_of(party)
    TvLink.create!(party: party, secret_digest: TvLink.digest_of(TvLink.generate_secret), expires_at: 12.hours.from_now)
  end

  # Everything a deletion may touch, read from the database.
  def stored_state
    { parties: Party.order(:id).map(&:attributes), memberships: PartyMembership.order(:id).map(&:attributes),
      tv_links: TvLink.order(:id).map(&:attributes), users: User.order(:id).pluck(:id, :email, :pseudo) }
  end

  def party_exists?(party) = Party.exists?(party.id)

  def memberships_of(party) = PartyMembership.where(party_id: party.id)

  def tv_links_of(party) = TvLink.where(party_id: party.id)

  def sign_in_through_form(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: valid_password } }
  end

  def page_csrf_token
    get "/users/edit"
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Sends the deletion as the signed-in account, with a valid token.
  def post_delete(party)
    post delete_path(party), headers: { "X-CSRF-Token" => page_csrf_token }
  end

  def response_text = Nokogiri::HTML(response.body).text.squish

  def message = I18n.t("parties.delete.errors.not_failed", locale: :fr)
end
