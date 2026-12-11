# Lookbook catalogue of the map island (/lookbook in development). The channel
# and the server are doubles: nothing reaches the network.
module ReactIslands
  # @logical_path Île React
  class MapIslandPreview < ViewComponent::Preview
    include Mounting

    # @label MJ, carte publiée
    def game_master_published
      mount_on_scene("map-island", island(:gm).merge(mapPublished: true), cable: samples.initial_state)
    end

    # @label MJ, carte non publiée
    def game_master_unpublished
      mount_on_scene("map-island", island(:gm).merge(mapPublished: false), cable: samples.initial_state)
    end

    # @label MJ, sans carte (génération)
    def game_master_without_map
      stub = { cable: samples.initial_state(map: nil, tokens: []),
               routes: [ samples.route("/parties/#{Samples::PARTY_ID}/map_preview", method: "POST", body: samples.draw) ] }
      mount_on_scene("map-island", island(:gm).merge(mapPublished: false), stub)
    end

    # @label MJ, génération en erreur
    def game_master_generation_error
      stub = { cable: samples.initial_state(map: nil, tokens: []),
               routes: [ samples.route("/parties/#{Samples::PARTY_ID}/map_preview", method: "POST", status: 422, body: { errors: [] }) ] }
      mount_on_scene("map-island", island(:gm).merge(mapPublished: false), stub)
    end

    # @label Joueur, carte publiée
    def player_published
      cable = samples.initial_state(map: samples.map(start_points: false), tokens: samples.tokens(player: true))
      mount_on_scene("map-island", island(:player), cable: cable)
    end

    # @label Joueur, carte non publiée (vide)
    def player_unpublished
      mount_on_scene("map-island", island(:player), cable: samples.initial_state(map: nil, tokens: []))
    end

    # @label Chargement (canal sans réponse)
    def loading
      mount_on_scene("map-island", island(:player), cable: [])
    end

    private

    def island(role)
      { partyId: Samples::PARTY_ID, role: role, labels: samples.map_labels(role: role) }
    end
  end
end
