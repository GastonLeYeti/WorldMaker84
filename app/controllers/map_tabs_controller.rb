# "Carte" tab of a party: page that mounts the React map island, for the game
# master and for the players alike. The page carries no map data: the grid and
# the pawns reach the island through the initial state of PartyChannel, which
# filters them by role (an unpublished map never reaches a player). The role
# handed to the island is read from PartyMembership, never from the request.
class MapTabsController < PartyShellController
  shell_tab :map

  def show
    @island_props = { partyId: party.id, role: current_party_role, labels: island_labels }
    # Publication state: told to the game master only, never hinted at to a player.
    @island_props.merge!(mapPublished: party.map_state&.published? || false, **game_master_combat_props) if game_master?
  end

  private

  def game_master? = current_party_role.to_s == "gm"

  # Texts of the island; the generation screen is the game master's alone, so
  # its texts, like those of the settings of the fog and of the creatures,
  # are never handed to a player. The combat texts reuse those of the combat
  # components.
  def island_labels
    labels = I18n.t("map_tabs.show.island").to_h.dup
    labels[:combat] = labels[:combat].merge(initiative_order: I18n.t("library_combat.initiative_order").to_h,
                                            movement: I18n.t("library_combat.movement_meter").to_h,
                                            secret_badge: I18n.t("library_combat.secret_badge").to_h,
                                            tactics: tactics_labels(labels[:combat][:tactics]))
    game_master? ? labels : labels.except(:generation, :fog_controls, :creatures)
  end

  # Texts of the tactics, with the words of the shapes and of the directions
  # shared with the component library.
  def tactics_labels(texts)
    sheet = I18n.t("library_zones").to_h
    shared = sheet[:playground].slice(:direction, :directions, :relations, :nobody, :touched_cells, :touched_names, :outcome, :in_range, :out_of_range)
    texts.merge(shared, shapes: sheet[:shapes], legend: sheet[:playground][:legend])
  end

  # Game master only: the sheets of the party (to match their pawns when
  # starting a combat) and the bestiary of its universe (to place a
  # creature). Explicit allow-lists.
  def game_master_combat_props
    characters = party.characters.includes(:token_position).order(:id).map do |character|
      { id: character.id, name: character.name, token_id: character.token_position&.id }
    end
    creatures = Creature.where(universe_id: party.universe_id).order(:name, :id).map do |creature|
      { id: creature.id, name: creature.name, hit_points: creature.hit_points }
    end
    { characters: characters, creatures: creatures }
  end
end
