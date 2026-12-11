# Lookbook catalogue of the parts of the map screen: canvas, pawn list, HUD
# panels, publication, generation.
module ReactIslands
  # @logical_path Île React
  class MapPartsPreview < ViewComponent::Preview
    include Mounting

    # @label Canevas, carte et pions
    def canvas
      mount_on_scene("map-canvas", { map: samples.map, tokens: samples.tokens, cell: 32, role: "gm" })
    end

    # @label Canevas, sans carte
    def canvas_empty
      mount_on_scene("map-canvas", { map: nil, tokens: [], cell: 32, role: "player" })
    end

    # @label Liste des pions, MJ
    def token_list_game_master
      mount_on_scene("map-token-list", { tokens: samples.tokens, role: "gm", labels: labels(:gm) })
    end

    # @label Liste des pions, joueur
    def token_list_player
      mount_on_scene("map-token-list", { tokens: samples.tokens(player: true), role: "player", labels: labels(:player) })
    end

    # @label Panneau Table, MJ
    def context_panel_game_master
      mount_on_scene("map-context-panel", { partyId: Samples::PARTY_ID, role: "gm", mapPublished: false, labels: labels(:gm) })
    end

    # @label Panneau Table, joueur
    def context_panel_player
      mount_on_scene("map-context-panel", { partyId: Samples::PARTY_ID, role: "player", labels: labels(:player) })
    end

    # @label Panneau Pions
    def selection_panel
      mount_on_scene("map-selection-panel", { tokens: samples.tokens, role: "gm", labels: labels(:gm) })
    end

    # @label Panneau Pions, vide
    def selection_panel_empty
      mount_on_scene("map-selection-panel", { tokens: [], role: "gm", labels: labels(:gm) })
    end

    # @label Panneau Légende et zoom
    def legend_panel
      mount_on_scene("map-legend-panel", { zoom: 1, labels: labels(:gm) })
    end

    # @label Publication, non publiée
    def publication_unpublished
      mount_on_scene("map-publication", { partyId: Samples::PARTY_ID, initiallyPublished: false, labels: labels(:gm)[:publication] })
    end

    # @label Publication, publiée
    def publication_published
      mount_on_scene("map-publication", { partyId: Samples::PARTY_ID, initiallyPublished: true, labels: labels(:gm)[:publication] })
    end

    # @label Publication, échec du serveur (au clic)
    def publication_failed
      stub = { routes: [ samples.route("/parties/#{Samples::PARTY_ID}/map/publish", method: "POST", status: 500) ] }
      mount_on_scene("map-publication", { partyId: Samples::PARTY_ID, initiallyPublished: false, labels: labels(:gm)[:publication] }, stub)
    end

    # @label Génération, tirage proposé
    def generation
      stub = { routes: [ samples.route("/parties/#{Samples::PARTY_ID}/map_preview", method: "POST", body: samples.draw) ] }
      mount_on_scene("map-generation", { partyId: Samples::PARTY_ID, labels: labels(:gm)[:generation] }, stub)
    end

    # @label Génération, tirage en cours
    def generation_loading
      stub = { routes: [ samples.route("/parties/#{Samples::PARTY_ID}/map_preview", method: "POST", pending: true) ] }
      mount_on_scene("map-generation", { partyId: Samples::PARTY_ID, labels: labels(:gm)[:generation] }, stub)
    end

    # @label Génération, erreur du serveur
    def generation_error
      stub = { routes: [ samples.route("/parties/#{Samples::PARTY_ID}/map_preview", method: "POST", status: 422, body: {}) ] }
      mount_on_scene("map-generation", { partyId: Samples::PARTY_ID, labels: labels(:gm)[:generation] }, stub)
    end

    # @label Aperçu d'un tirage
    def draw_preview
      generation = labels(:gm)[:generation]
      mount_on_scene("map-preview", { labels: generation, preview: { seed: 4_821_907, map: samples.map } })
    end

    # @label Aperçu, aucun tirage
    def draw_preview_empty
      mount_on_scene("map-preview", { labels: labels(:gm)[:generation], preview: nil })
    end

    # @label Dimensions de la grille
    def size_field
      mount_on_scene("map-size-field", { labels: labels(:gm)[:generation], initial: { choice: "custom", width: "24", height: "16" }, errors: {} })
    end

    # @label Dimensions, valeurs refusées
    def size_field_errors
      errors = { width: [ "Largeur invalide" ], height: [] }
      mount_on_scene("map-size-field", { labels: labels(:gm)[:generation], initial: { choice: "custom", width: "999", height: "16" }, errors: errors })
    end

    private

    def labels(role)
      samples.map_labels(role: role)
    end
  end
end
