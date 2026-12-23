# Helpers for the acceptance specs of the prepared guest list of a party (step
# « Joueurs » of the creation: a plain list, nothing sent at creation).
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones), on top of the creation contract of
# spec/support/party_creation_helpers.rb:
# - creation parameter `party[invitee_ids][]`: readable identifiers
#   ("#XYZ-1234"), 10 at most, no duplicate, never the game master, each one an
#   existing account that is not deleted. Otherwise the creation is refused
#   (422) with one message per faulty identifier and nothing is written.
#   Messages in config/locales/fr.yml, interpolating `%{readable_id}`:
#   `parties.prepared_invitees.errors.unknown` (unknown or deleted account:
#   a deleted account is not revealed), `.duplicate`, `.self`; and
#   `parties.prepared_invitees.errors.too_many` for more than 10.
# - the list is stored with the party; no PartyInvitation, no e-mail, no
#   broadcast is emitted by the creation.
# - read: `GET /parties/:party_id/prepared_invitees` (JSON), loaded through
#   PartyScoped, game master of the party only (a player, a stranger and a
#   player of another table get the 404 of an unknown party; a visitor 401 in
#   JSON). Body: `{ "prepared_invitees": [ { "pseudo", "readable_id" } ] }`
#   built with PublicAccountProjection (never an e-mail address).
# - removal without invitation: `DELETE /parties/:party_id/prepared_invitees`
#   with the parameter `readable_id`, game master only, answers 2xx (JSON) or
#   a redirect (HTML). Inviting a listed person with the existing action
#   (`POST /parties/:party_id/invitations`) removes that person from the list.
# - existence check of an identifier: `GET /account_lookup?readable_id=...`
#   (JSON), signed-in accounts only (visitor: 401 in JSON). Found: 200 with
#   `{ "account": { "pseudo", "readable_id" } }`; unknown or deleted: 404 with
#   `{ "error": I18n.t("account_lookup.errors.not_found") }`. Rate limited per
#   account: beyond the limit, 429.
module PreparedInviteesHelpers
  JSON_HEADERS = { "ACCEPT" => "application/json" }.freeze

  def prepared_invitees_path(party) = "/parties/#{party.id}/prepared_invitees"

  def account_lookup_path = "/account_lookup"

  # An account whose readable identifier is forced to +readable_id+ (the
  # column is attr_readonly: written by a direct update).
  def account_with_readable_id(readable_id, pseudo: "Invité #{readable_id}")
    create(:user, pseudo: pseudo).tap do |account|
      User.where(id: account.id).update_all(readable_id: readable_id)
      account.reload
    end
  end

  def delete_account!(account) = User.where(id: account.id).update_all(deleted_at: Time.current)

  def json_body = JSON.parse(response.body)

  def read_prepared_invitees(party)
    get prepared_invitees_path(party), headers: JSON_HEADERS
  end

  def json_mutation_headers = JSON_HEADERS.merge("X-CSRF-Token" => page_csrf_token)

  def invitation_broadcasts_to(account)
    ActionCable.server.pubsub.broadcasts(PartyInvitationChannel.broadcasting_for(account))
  end

  def error_message(key, readable_id = nil)
    I18n.t("parties.prepared_invitees.errors.#{key}", readable_id: readable_id, locale: :fr)
  end
end
