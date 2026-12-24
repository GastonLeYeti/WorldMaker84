# Weapons a member may use during a combat: every weapon of the universe of the
# party for the game master, those the race and the job of his character may
# equip for a player, none without a sheet (docs/combat.md, « Choix de l'arme, portée et cibles »). A
# weapon the player may not equip is not found, exactly like an unknown one.
class CombatWeapons
  def self.for_game_master(party) = new(party) { true }

  def self.for_player(party, user)
    character = party.characters.find_by(user_id: user.id)
    new(party) { |weapon| character && weapon.equippable_by?(race: character.race, job: character.job) }
  end

  # The block tells whether a weapon is allowed to the member.
  def initialize(party, &allowed)
    @allowed = allowed
    @weapons = Armory.category_weapon.where(universe_id: party.universe_id)
  end

  def all
    @weapons.includes(:allowed_races, :allowed_jobs).order(:name, :id).select(&@allowed)
  end

  def find(id)
    weapon = @weapons.find(id)
    @allowed.call(weapon) ? weapon : raise(ActiveRecord::RecordNotFound)
  end
end
