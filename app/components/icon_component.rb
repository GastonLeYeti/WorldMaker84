# Inline stroke SVG icon (never an emoji). Decorative: the accessible name
# always comes from the control that holds it.
class IconComponent < ViewComponent::Base
  # Stroke paths of every icon, shared with the React icons of the island
  # (app/frontend/components/combat/Icon.jsx): one source for every drawing.
  PATHS = JSON.parse(Rails.root.join("app/frontend/lib/icon_paths.json").read, symbolize_names: true).freeze

  def initialize(name:)
    raise ArgumentError, "unknown icon #{name.inspect}" unless PATHS.key?(name)

    @name = name
    super()
  end

  def call
    tag.svg(class: "ds-icon", viewBox: "0 0 24 24", fill: "none", stroke: "currentColor",
            "stroke-width": 2, "stroke-linecap": "round", "stroke-linejoin": "round",
            "aria-hidden": "true", focusable: "false") do
      safe_join(PATHS.fetch(@name).map { |path| tag.path(d: path) })
    end
  end
end
