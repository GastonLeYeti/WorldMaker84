# Makes an account a player of the party designated by a shareable code. The
# outcome is a Result: the membership, or nothing at all. Every refusal (blank,
# oversized or unknown code, revoked or regenerated code, closed party, full
# party) is the same `nil`, so that the caller cannot tell them apart. Only the
# pending codes are searched. The caller has already authorized the account.
class PartyCodeJoin
  MAX_CODE_LENGTH = 64

  def initialize(user:, code:)
    @user = user
    @code = code
  end

  # Returns the (new or existing) PartyMembership, or nil on any refusal.
  def call
    invitation = find_pending_code
    return nil if invitation.nil?

    join(invitation.party)
  end

  private

  def find_pending_code
    return unless @code.is_a?(String) && @code.present? && @code.length <= MAX_CODE_LENGTH

    PartyInvitation.kind_code.pending.includes(:party).find_by(code: @code)
  end

  # The party row is locked so that two concurrent entries cannot both take the
  # last seat; the state is checked again under the lock.
  def join(party)
    party.with_lock do
      next nil if party.closed?

      existing = party.party_memberships.find_by(user_id: @user.id)
      next existing if existing

      create_membership(party)
    end
  end

  def create_membership(party)
    membership = party.party_memberships.build(user: @user, role: :player)
    membership.save ? membership : nil
  rescue ActiveRecord::RecordNotUnique
    nil
  end
end
