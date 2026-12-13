# Small figure with its label (hit points, defense, initiative). The value is
# a server figure written as-is; +hint+ states how it is obtained when the
# rule is worth showing. A secret tile (what only the game master sees)
# carries the secret badge instead of the figure.
class StatTileComponent < ViewComponent::Base
  def initialize(label:, value:, hint: nil, secret: false)
    @label = label
    @value = value
    @hint = hint
    @secret = secret
    super()
  end

  def call
    tag.div(class: class_names("ds-stat-tile", "ds-stat-tile--secret": @secret)) do
      safe_join([ tag.span(@label, class: "ds-stat-tile__label"),
                  tag.span(value_node, class: "ds-stat-tile__value ds-tabular"),
                  (tag.span(@hint, class: "ds-stat-tile__hint") if @hint) ].compact)
    end
  end

  private

  def value_node
    @secret ? safe_join([ @value, render(SecretBadgeComponent.new) ], " ") : @value
  end
end
