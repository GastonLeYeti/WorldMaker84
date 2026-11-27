# Answers a nominative invitation on behalf of its invitee. Accepting makes the
# account a player of the party and marks the invitation accepted in one
# transaction; the party row is locked so that two concurrent acceptances cannot
# both take the last seat, and the invitation state is checked again under the
# lock. The caller has already loaded the invitation through the policy scope
# and authorized the account.
class PartyInvitationResponse
  # Outcome of an answer: the new membership (accept only) or the refusal reason.
  Result = Struct.new(:membership, :error, keyword_init: true) do
    def success? = error.nil?
  end

  def initialize(invitation:)
    @invitation = invitation
  end

  def accept
    party = @invitation.party
    party.with_lock do
      @invitation.reload
      next Result.new(error: :not_pending) unless @invitation.pending?
      next Result.new(error: :party_closed) if party.closed?

      create_membership(party)
    end
  end

  def decline
    @invitation.with_lock do
      next Result.new(error: :not_pending) unless @invitation.pending?

      @invitation.update!(state: :declined)
      Result.new
    end
  end

  private

  def create_membership(party)
    membership = party.party_memberships.find_by(user_id: @invitation.invited_user_id)
    membership ||= party.party_memberships.build(user_id: @invitation.invited_user_id, role: :player)
    return Result.new(error: :party_full) unless membership.save

    @invitation.update!(state: :accepted)
    Result.new(membership: membership)
  end
end
