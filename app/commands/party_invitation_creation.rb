# Creates the nominative invitation of an account designated by its readable
# identifier, on behalf of the game master of a party. The outcome is a Result:
# either the created invitation or the i18n key of the refusal. Nothing is
# created on refusal. The caller has already authorized the game master.
class PartyInvitationCreation
  Result = Data.define(:invitation, :error) do
    def success? = error.nil?
  end

  def initialize(party:, creator:, readable_id:)
    @party = party
    @creator = creator
    @readable_id = readable_id.to_s.strip.upcase
  end

  def call
    invitee = find_invitee
    return failure(:unknown_readable_id) if invitee.nil?
    return failure(:self_invitation) if invitee.id == @creator.id
    return failure(:already_member) if @party.party_memberships.exists?(user_id: invitee.id)

    create_invitation(invitee)
  end

  private

  def find_invitee
    return if @readable_id.blank?

    User.where(deleted_at: nil).find_by(readable_id: @readable_id)
  end

  # The model validation (single pending invitation per account) and the unique
  # index back the duplicate check against a concurrent request.
  def create_invitation(invitee)
    invitation = PartyInvitation.create(party: @party, creator: @creator, invited_user: invitee,
                                        kind: :nominative, state: :pending)
    return failure(:already_invited) if invitation.errors.of_kind?(:invited_user, :taken)
    return failure(:unknown_readable_id) unless invitation.persisted?

    # Invited now: the person leaves the guest list prepared at the creation.
    @party.prepared_invitees.where(user: invitee).delete_all
    Result.new(invitation: invitation, error: nil)
  rescue ActiveRecord::RecordNotUnique
    failure(:already_invited)
  end

  def failure(key) = Result.new(invitation: nil, error: key)
end
