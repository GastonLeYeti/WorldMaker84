# Revokes a nominative invitation that is still pending. The rows are locked in
# the order an acceptance uses them (the party, then the invitation), so that a
# revocation and an answer of the invitee cannot both succeed; the state is
# read again under the locks. The caller has already loaded the invitation
# inside its party and authorized the game master.
class PartyInvitationRevocation
  def initialize(invitation:)
    @invitation = invitation
  end

  # Returns whether the invitation was revoked (false: no longer pending).
  def call
    @invitation.party.with_lock do
      @invitation.lock!
      next false unless @invitation.pending?

      @invitation.update!(state: :revoked)
    end
  end
end
