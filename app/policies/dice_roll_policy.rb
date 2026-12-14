# The dice history of a table is readable by every member of the party (game
# master and players), by nobody else; it is append-only, so no one updates or
# destroys a roll. The role is read from PartyMembership (Party#role_of), never
# from a parameter. Any member creates a roll.
class DiceRollPolicy < ApplicationPolicy
  def show? = member?

  # Every member of the table may roll; the author is the signed-in account.
  def create? = member?

  # Rolls of the parties the user is a member of; nothing for a visitor.
  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none if user.nil?

      scope.where(party_id: PartyMembership.where(user_id: user.id).select(:party_id))
    end
  end

  private

  def member?
    return false if user.nil? || !record.is_a?(DiceRoll) || record.party.nil? || !record.party.persisted?

    %w[gm player].include?(record.party.role_of(user))
  end
end
