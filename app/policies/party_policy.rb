# Walls parties off by membership. The role is read from PartyMembership only
# (through Party#role_of), never from the account or from request parameters.
class PartyPolicy < ApplicationPolicy
  # Any signed-in user may list parties (the listing is filtered by the scope)
  # and create one.
  def index? = signed_in?
  def create? = signed_in?

  # Any member, game master or player.
  def show? = member?

  # Only the game master of this very party, and never once it is closed
  # (a closed party is an archive: read-only, kept).
  def update? = game_master? && !record.closed?
  def destroy? = game_master? && !record.closed?

  # Publish the pitch to the players: the game master of this very party only,
  # never once it is closed.
  def publish_pitch? = update?

  # Close the party for good: the game master of this very party only. Whether
  # the party can still be closed (ready, not yet closed) is a business rule
  # answered with a message, not an authorization.
  def close? = game_master?

  # Cancel a party still being generated: game master only. That the party is
  # still "generating" is a business rule answered with a message.
  def cancel? = game_master?

  # Delete a failed party: game master only. That the party is "failed" is a
  # business rule answered with a message.
  def delete_failed? = game_master?

  # Open, replace, extend and cut the TV mode link: game master only.
  def manage_tv_link? = game_master?

  # Parties the user belongs to, whatever the role; nothing for a visitor.
  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none if user.nil?

      scope.where(id: PartyMembership.where(user_id: user.id).select(:party_id))
    end
  end

  private

  def signed_in? = !user.nil?

  def member? = signed_in? && persisted_party? && !record.role_of(user).nil?

  def game_master? = signed_in? && persisted_party? && record.role_of(user) == "gm"

  # Party.new / the Party class carry no membership: nothing to grant.
  def persisted_party? = record.is_a?(Party) && record.persisted?
end
