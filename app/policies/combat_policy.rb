# The combat of a party is read by its members (each through the projection
# of his role) and run by its game master only: start, next turn, order of a
# tie, end. The role is read from PartyMembership (Party#role_of).
class CombatPolicy < ApplicationPolicy
  def show? = %w[gm player].include?(role)
  def create? = game_master?
  def destroy? = game_master?
  def next_turn? = game_master?
  def reorder? = game_master?
  def close_placement? = game_master?

  private

  def role = !user.nil? && record.is_a?(Combat) && record.party ? record.party.role_of(user) : nil

  def game_master? = role == "gm"
end
