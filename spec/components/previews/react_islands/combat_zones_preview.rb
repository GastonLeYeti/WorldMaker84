# Lookbook catalogue of the proposed shapes of the area attacks: a comparison
# sheet, then a piece of map to try them on. Nothing here is wired to the game.
module ReactIslands
  # @logical_path Île React
  class CombatZonesPreview < ViewComponent::Preview
    include Mounting

    # @label Formes de zone, vue d'ensemble
    def overview
      mount_on_scene("zone-overview", { scenes: ZoneSamples.scenes, comparison: ZoneSamples.comparison, labels: ZoneSamples.labels(:overview) })
    end

    # @label Formes de zone, à essayer sur la carte
    def playground
      mount_on_scene("zone-playground", {
        map: ZoneSamples.playground_map, tokens: ZoneSamples.playground_tokens, range: ZoneSamples::WEAPON_RANGE,
        initial: { shape: "circle", aim: { x: 7, y: 4 }, direction: "e" }, labels: ZoneSamples.labels(:playground)
      })
    end
  end
end
