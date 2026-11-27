# Access to the sessions of a party. The role is read from PartyMembership
# only, never from the request.
class GameSessionPolicy < ApplicationPolicy
  # Any member of the session's party, game master or player, reads and gives
  # his own answer (the answer is always the current user's, never another
  # member's).
  def show? = member?
  def answer? = member?

  # Sessions of the parties the user belongs to; nothing for a visitor.
  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none if user.nil?

      scope.where(party_id: PartyMembership.where(user_id: user.id).select(:party_id))
    end
  end

  private

  def member? = !user.nil? && record.is_a?(GameSession) && PartyMembership.exists?(party_id: record.party_id, user_id: user.id)
end
