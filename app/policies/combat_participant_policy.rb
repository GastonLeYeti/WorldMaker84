# Participants of a combat: added and removed by the game master; their action
# economy is checked by the game master for anybody, by a player for the
# participant of his own character only (another one: denied, hence a 404).
class CombatParticipantPolicy < ApplicationPolicy
  def create? = game_master?
  def destroy? = game_master?
  def update? = game_master? || own_character?

  # Cells, weapons, range and area of the participant: a player for his own
  # character, on a published map only (nothing of a draft map is served).
  def aim? = game_master? || (own_character? && record.combat.party.map_state&.published? == true)

  # Showing an aim to the game master: the player only.
  def show_aim? = !game_master? && aim?

  # Participants of the combats of the parties the user is a member of.
  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none if user.nil?

      parties = PartyMembership.where(user_id: user.id).select(:party_id)
      scope.where(combat_id: Combat.where(party_id: parties).select(:id))
    end
  end

  private

  def role
    return nil if user.nil? || !record.is_a?(CombatParticipant)

    record.combat&.party&.role_of(user)
  end

  def game_master? = role == "gm"

  def own_character? = role == "player" && record.character&.user_id == user.id
end
