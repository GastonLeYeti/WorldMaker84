# Walls universes off by ownership. Official universes are readable by any
# signed-in account and writable by nobody; any other universe belongs to its
# game master alone.
class UniversePolicy < ApplicationPolicy
  def show? = signed_in? && (record.official? || owner?)
  def update? = signed_in? && !record.official? && owner?
  def destroy? = update?

  # Official universes plus the ones owned by the user; nothing for a visitor.
  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none if user.nil?

      scope.where(official: true).or(scope.where(owner_id: user.id))
    end
  end

  private

  def signed_in? = !user.nil?

  def owner? = !record.owner_id.nil? && record.owner_id == user.id
end
