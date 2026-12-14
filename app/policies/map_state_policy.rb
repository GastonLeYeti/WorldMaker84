# The map of a party is read and written by the game master of that very party
# only. A player's view of the map goes through a projection (never this
# policy). The role is read from PartyMembership (Party#role_of).
class MapStatePolicy < ApplicationPolicy
  def show? = game_master?
  def create? = game_master?
  def update? = game_master?
  def destroy? = game_master?
  def publish? = game_master?
  def switch_fog_memory? = game_master?

  # Maps of the parties the user leads; nothing for a visitor.
  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none if user.nil?

      scope.where(party_id: PartyMembership.where(user_id: user.id, role: :gm).select(:party_id))
    end
  end

  private

  def game_master?
    !user.nil? && record.is_a?(MapState) && record.party&.persisted? && record.party.role_of(user) == "gm"
  end
end
