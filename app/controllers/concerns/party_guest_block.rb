# Data of the « Joueurs et invitations » block of the game master's Partie tab:
# seats taken, people of the prepared list, pending nominative invitations.
# Every account goes through PublicAccountProjection (pseudo and readable
# identifier, never an e-mail address). The party code is not part of it: the
# island reads it through GET /parties/:party_id/code.
module PartyGuestBlock
  extend ActiveSupport::Concern

  private

  def party_guest_block_props
    {
      partyId: party.id,
      closed: party.closed?,
      players: { count: party.party_memberships.player.count, max: PartyMembership::MAX_PLAYERS },
      prepared: PublicAccountProjection.call(party.prepared_invitee_accounts.where(deleted_at: nil).order(:pseudo, :id)),
      pending: pending_invitations,
      labels: I18n.t("gm_party_tabs.show.players").to_h
    }
  end

  # Oldest first. A deleted account can no longer answer: it is left out, like
  # in the prepared list.
  def pending_invitations
    invitations = party_scoped(PartyInvitation).kind_nominative.pending.includes(:invited_user)
                                               .where(users: { deleted_at: nil }).references(:invited_user).order(:id)
    invitations.map { |invitation| PublicAccountProjection.call(invitation.invited_user).merge(id: invitation.id) }
  end
end
