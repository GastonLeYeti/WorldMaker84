# Helpers for the "revoke a pending nominative invitation" specs.
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - route `DELETE /parties/:party_id/invitations/:id`, action
#   `party_invitations#destroy`, route name `party_invitation`; the party is
#   loaded through PartyScoped, the invitation is searched among the nominative
#   invitations of that party, `PartyInvitationPolicy#revoke?` authorizes;
# - success: 204 without a body in JSON (like the party code); in HTML, redirect
#   to the party tab with the notice `party_invitations.revoked`;
# - invitation accepted, declined or already revoked: 422 in JSON,
#   `{ "error": <party_invitations.errors.not_pending> }`, nothing changes. The
#   state is checked under a lock, on fresh data;
# - 404: player, stranger, invitee, game master of another table, invitation of
#   another party, unknown invitation, code invitation (it has its own route);
# - a closed party stays read-only (403, PartyScoped).
module PartyInvitationRevocationHelpers
  def revocation_path(party, id) = "/parties/#{party.id}/invitations/#{id}"

  # Revokes as the signed-in account, with a valid token by default. The route
  # is checked first: without it, every expected 404 would pass for nothing.
  def revoke_invitation(party, id, token: page_csrf_token, accept: "application/json")
    path = revocation_path(party, id)
    expect(Rails.application.routes.recognize_path(path, method: :delete))
      .to include(controller: "party_invitations", action: "destroy")
    delete path, headers: { "ACCEPT" => accept, "X-CSRF-Token" => token }
  end

  def memberships_state = PartyMembership.order(:id).map(&:attributes)
end
