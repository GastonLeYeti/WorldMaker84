# Lookbook catalogue of the map controls of the combat table: mode, vision,
# fog legend, editor toolbar, zoom and reconnection notice.
module ReactIslands
  # @logical_path Île React
  class CombatMapPreview < ViewComponent::Preview
    include Mounting

    EDITOR_TOOLS = %w[terrain wall city building start eraser].freeze

    # @label Mode de jeu, combat indisponible (raison écrite)
    def combat_mode_locked
      mount_on_scene("combat-mode-toggle", { initial: "exploration", combatAvailable: false, reason: I18n.t("map_tabs.show.island.hud.combat_unavailable"), labels: samples_c.labels(:combat_mode) })
    end

    # @label Mode de jeu, Exploration
    def combat_mode_exploration
      mount_on_scene("combat-mode-toggle", { initial: "exploration", combatAvailable: true, labels: samples_c.labels(:combat_mode) })
    end

    # @label Mode de jeu, Combat actif
    def combat_mode_combat
      mount_on_scene("combat-mode-toggle", { initial: "combat", combatAvailable: true, labels: samples_c.labels(:combat_mode) })
    end

    # @label Rayon de vision, calculé
    def vision_radius_computed
      mount_on_scene("vision-radius-stepper", { radius: 4, labels: samples_c.labels(:vision_radius) })
    end

    # @label Rayon de vision, forcé par le MJ
    def vision_radius_forced
      mount_on_scene("vision-radius-stepper", { radius: 6, computed: 4, forced: true, labels: samples_c.labels(:vision_radius) })
    end

    # @label Rayon de vision, minimum
    def vision_radius_minimum
      mount_on_scene("vision-radius-stepper", { radius: 1, computed: 3, forced: true, labels: samples_c.labels(:vision_radius) })
    end

    # @label Légende du brouillard, joueur
    def fog_legend_player
      mount_on_scene("fog-legend", { role: "player", labels: samples_c.labels(:fog_legend) })
    end

    # @label Légende du brouillard, MJ (sans brouillard)
    def fog_legend_game_master
      mount_on_scene("fog-legend", { role: "gm", labels: samples_c.labels(:fog_legend) })
    end

    # One preview per tool, each with its own active state.
    EDITOR_TOOLS.each do |tool|
      define_method(:"map_editor_toolbar_#{tool}") do
        mount_on_scene("map-editor-toolbar", { activeTool: tool, canUndo: true, canRedo: tool == "eraser", labels: samples_c.labels(:map_editor) })
      end
    end

    # @label Éditeur de carte, historique vide
    def map_editor_toolbar_empty_history
      mount_on_scene("map-editor-toolbar", { activeTool: "terrain", canUndo: false, canRedo: false, labels: samples_c.labels(:map_editor) })
    end

    # @label Zoom, 50 % (minimum)
    def map_zoom_minimum
      mount_on_scene("map-zoom-control", { zoom: 0.5, labels: samples_c.labels(:map_zoom) })
    end

    # @label Zoom, 100 %
    def map_zoom_default
      mount_on_scene("map-zoom-control", { zoom: 1, labels: samples_c.labels(:map_zoom) })
    end

    # @label Zoom, 200 % (maximum)
    def map_zoom_maximum
      mount_on_scene("map-zoom-control", { zoom: 2, labels: samples_c.labels(:map_zoom) })
    end

    # @label Reconnexion, au-delà d'une seconde
    def reconnect_indicator
      mount_on_scene("reconnect-indicator", { connected: false, delayMs: 0, labels: samples_c.labels(:reconnect) })
    end

    # @label Reconnexion, connecté (rien à afficher)
    def reconnect_indicator_connected
      mount_on_scene("reconnect-indicator", { connected: true, labels: samples_c.labels(:reconnect) })
    end

    private

    def samples_c
      CombatSamples
    end
  end
end
