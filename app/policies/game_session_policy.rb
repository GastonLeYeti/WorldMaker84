# Access to the sessions of a party. The role is read from PartyMembership
# only, never from the request.
class GameSessionPolicy < ApplicationPolicy
  # Any member of the session's party, game master or player, reads and gives
  # his own answer (the answer is always the current user's, never another
  # member's).
  def show? = member?
  def answer? = member?

  # Only the game master of the session's party proposes, changes or deletes a
  # session; a player is refused even with a forged request.
  def create? = game_master?
  def update? = game_master?
  def destroy? = game_master?

  # Sessions of the parties the user belongs to; nothing for a visitor.
  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none if user.nil?

      scope.where(party_id: PartyMembership.where(user_id: user.id).select(:party_id))
    end
  end

  private

  def member? = !user.nil? && record.is_a?(GameSession) && PartyMembership.exists?(party_id: record.party_id, user_id: user.id)

  def game_master?
    !user.nil? && record.is_a?(GameSession) && PartyMembership.gm.exists?(party_id: record.party_id, user_id: user.id)
  end
end
