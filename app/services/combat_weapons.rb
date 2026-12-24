# Weapons offered to the current participant of a combat: every weapon of the
# universe of the party for the game master, those the race and the job of the
# character may equip for its player (docs/combat.md, « Choix de l'arme »). A
# weapon the player may not equip is not found, exactly like an unknown one.
class CombatWeapons
  # +character+: the character of the player who asks, nil for the game master.
  def initialize(party, character: nil)
    @character = character
    @weapons = Armory.category_weapon.where(universe_id: party.universe_id)
  end

  def all
    @weapons.includes(:allowed_races, :allowed_jobs).order(:name, :id).select { |weapon| allowed?(weapon) }
  end

  def find(id)
    weapon = @weapons.find(id)
    allowed?(weapon) ? weapon : raise(ActiveRecord::RecordNotFound)
  end

  private

  def allowed?(weapon) = @character.nil? || weapon.equippable_by?(race: @character.race, job: @character.job)
end
