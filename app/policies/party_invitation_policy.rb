# Invitations of a party are managed by its game master only. An invited account
# sees its own pending nominative invitations, nothing else. The role is read
# from PartyMembership (Party#role_of), never from a parameter.
class PartyInvitationPolicy < ApplicationPolicy
  def index? = false

  def show? = game_master? || own_pending_nominative?
  def create? = game_master?
  def revoke? = game_master?

  # Answering an invitation: only its own invitee, while it is pending.
  def accept? = own_pending_nominative?
  def decline? = own_pending_nominative?

  # Entering a party code: any signed-in account (the code decides, not the role).
  def join? = !user.nil?

  # Game master: every invitation of his parties. Invited account: its own
  # pending nominative invitations. Nothing for a visitor.
  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none if user.nil?

      managed = scope.where(party_id: PartyMembership.where(user_id: user.id, role: :gm).select(:party_id))
      own = scope.where(invited_user_id: user.id, kind: :nominative, state: :pending)
      managed.or(own)
    end
  end

  private

  def game_master?
    !user.nil? && record.is_a?(PartyInvitation) && record.party&.persisted? && record.party.role_of(user) == "gm"
  end

  def own_pending_nominative?
    !user.nil? && record.is_a?(PartyInvitation) && record.invited_user_id == user.id &&
      record.kind_nominative? && record.pending?
  end
end
