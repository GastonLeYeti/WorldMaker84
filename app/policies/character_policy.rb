# A sheet belongs to its owner, who reads and modifies it, and is readable by
# the game master of its party. The role is read from PartyMembership
# (Party#role_of), never from a parameter. Nobody destroys a sheet here.
class CharacterPolicy < ApplicationPolicy
  def show? = owner_player? || game_master?
  def create? = owner_player?
  def update? = owner_player?

  # Manual adjustment of the vision radius: the game master of the party only.
  def adjust_vision? = game_master?

  # Damage and healing (current hit points): the game master of the party only.
  def change_hit_points? = game_master?

  # Own sheets, plus every sheet of the parties the user is game master of.
  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none if user.nil?

      led = PartyMembership.where(user_id: user.id, role: :gm).select(:party_id)
      scope.where(user_id: user.id).or(scope.where(party_id: led))
    end
  end

  private

  def sheet? = !user.nil? && record.is_a?(Character) && record.party&.persisted?

  def owner_player?
    sheet? && record.user_id == user.id && record.party.role_of(user) == "player"
  end

  def game_master?
    sheet? && record.party.role_of(user) == "gm"
  end
end
