# Content of a universe (races, jobs) inherits the walls of its universe: it
# is readable where the universe is visible (official, or owned by the user)
# and writable only by the owner of a non official universe. Nothing for a
# visitor.
class UniverseContentPolicy < ApplicationPolicy
  def show? = universes_allow?(:show?)
  def create? = universes_allow?(:update?)
  def update? = universes_allow?(:update?)
  def destroy? = universes_allow?(:update?)

  # Records of the universes visible to the user; nothing for a visitor.
  class Scope < ApplicationPolicy::Scope
    def resolve
      scope.where(universe_id: UniversePolicy::Scope.new(user, Universe).resolve.select(:id))
    end
  end

  private

  # A right holds only when UniversePolicy grants it on every universe the
  # record belongs to: the stored one and the one assigned in memory. Moving a
  # record into or out of a foreign or official universe is therefore denied,
  # and a record without an existing universe gets no right.
  def universes_allow?(right)
    universes.none?(&:nil?) &&
      universes.all? { |universe| UniversePolicy.new(user, universe).public_send(right) }
  end

  # Stored and assigned universes, as saved in the database; nil stands for a
  # missing one.
  def universes
    @universes ||= [ stored_universe, assigned_universe ].uniq
  end

  # Universe the record belongs to in the database; for a new record, the
  # assigned one.
  def stored_universe
    stored_id = record.universe_id_in_database
    stored_id.nil? ? assigned_universe : Universe.find_by(id: stored_id)
  end

  # Universe assigned to the record, re-read from the database so that
  # in-memory changes to its owner or official flag cannot widen the rights.
  # An unsaved universe counts as missing: content is only ever attached to an
  # existing universe, whose creation follows its own authorization.
  def assigned_universe
    @assigned_universe ||= begin
      universe = record.universe
      universe&.persisted? ? Universe.find_by(id: universe.id) : nil
    end
  end
end
