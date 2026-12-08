# Pawns are readable by the game master, and by the players of the party of the
# map once it is published; writable by the game master only, except that a player moves the pawn of
# his own character once the map is published (before that the map is invisible
# to the players: denied, hence a 404). The role is read from PartyMembership
# (Party#role_of), never from a parameter.
class TokenPositionPolicy < ApplicationPolicy
  def show? = game_master? || (player? && record.map_state.published?)
  def create? = game_master?
  def update? = game_master? || (own_pawn? && record.map_state.published?)
  def destroy? = game_master?

  # Pawns of the parties the user is a member of; nothing for a visitor.
  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none if user.nil?

      scope.where(map_state_id: MapState.where(party_id: PartyMembership.where(user_id: user.id).select(:party_id)).select(:id))
    end
  end

  private

  def role = pawn? ? record.map_state.party.role_of(user) : nil

  def pawn? = !user.nil? && record.is_a?(TokenPosition) && record.map_state&.party&.persisted?

  def member? = %w[gm player].include?(role)

  def game_master? = role == "gm"

  def player? = role == "player"

  def own_pawn? = player? && record.character.user_id == user.id
end
