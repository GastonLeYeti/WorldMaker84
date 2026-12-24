# Lookbook catalogue of the shapes of the area attacks: a comparison sheet, then
# a piece of map with walls to try them on. The touched cells are computed by the
# rule of the game (Rules::AreaShapes).
module ReactIslands
  # @logical_path Île React
  class CombatZonesPreview < ViewComponent::Preview
    include Mounting

    # @label Formes de zone, vue d'ensemble
    def overview
      mount_on_scene("zone-overview", { scenes: ZoneSamples.scenes, walls: ZoneSamples.walls, comparison: ZoneSamples.comparison, labels: ZoneSamples.labels(:overview) })
    end

    # @label Formes de zone, à essayer sur la carte
    def playground
      mount_on_scene("zone-playground", {
        map: ZoneSamples.playground_map, effects: ZoneSamples.playground_effects, tokens: ZoneSamples.playground_tokens, range: ZoneSamples::WEAPON_RANGE,
        initial: { shape: "circle", aim: { x: 7, y: 4 }, direction: "e" }, labels: ZoneSamples.labels(:playground)
      })
    end
  end
end
