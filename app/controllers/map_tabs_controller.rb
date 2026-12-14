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
    @island_props[:mapPublished] = party.map_state&.published? || false if current_party_role.to_s == "gm"
  end

  private

  # Texts of the island; the generation screen is the game master's alone, so
  # its texts, like those of the settings of the fog, are never handed to a
  # player.
  def island_labels
    labels = I18n.t("map_tabs.show.island").to_h
    current_party_role.to_s == "gm" ? labels : labels.except(:generation, :fog_controls)
  end
end
