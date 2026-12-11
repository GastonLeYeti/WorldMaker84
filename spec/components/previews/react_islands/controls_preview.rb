# Lookbook catalogue of the React controls shared by the screens, and of the
# demonstration island.
module ReactIslands
  # @logical_path Île React
  class ControlsPreview < ViewComponent::Preview
    include Mounting

    # @label Contrôle segmenté
    def segmented
      labels = samples.planning_labels
      options = %w[present maybe absent].map { |status| [ status, labels[:"answer_#{status}"] ] }
      mount("segmented", { label: labels[:answers_group], options: options, initial: "maybe" })
    end

    # @label Contrôle segmenté, choix indisponible
    def segmented_disabled_choice
      hud = samples.map_labels[:hud]
      options = [ [ "exploration", hud[:exploration] ], [ "combat", hud[:combat] ] ]
      mount("segmented", { label: hud[:mode], options: options, initial: "exploration", disabledValues: [ "combat" ] })
    end

    # @label Île de démonstration, canal connecté
    def demo_connected
      mount("demo-island", { labels: demo_labels }, cable: [ { message: "Bonjour" } ])
    end

    private

    def demo_labels
      I18n.t("demo.island.show.island").to_h
    end
  end
end
