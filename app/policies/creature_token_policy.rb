# Creature instances on the map are placed, moved, removed and wounded by the
# game master of the party only; a player sees them through a projection,
# never this policy (denied, hence a 404). The role is read from
# PartyMembership (Party#role_of), never from a parameter.
class CreatureTokenPolicy < ApplicationPolicy
  def create? = game_master?
  def update? = game_master?
  def destroy? = game_master?
  def change_hit_points? = game_master?

  # Instances of the maps of the parties the user leads; nothing otherwise.
  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none if user.nil?

      led = PartyMembership.where(user_id: user.id, role: :gm).select(:party_id)
      scope.where(map_state_id: MapState.where(party_id: led).select(:id))
    end
  end

  private

  def game_master?
    !user.nil? && record.is_a?(CreatureToken) && record.map_state&.party&.role_of(user) == "gm"
  end
end
