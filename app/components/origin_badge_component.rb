# Origin badge: the source universe a template (race, job) was picked from.
# Renders nothing for a template that has no source universe. No colour per
# universe; the name is the badge.
class OriginBadgeComponent < ViewComponent::Base
  def initialize(universe:)
    @universe = universe
    super()
  end

  def render? = @universe.present?

  def call
    tag.span(class: "ds-origin-badge") do
      safe_join([ render(IconComponent.new(name: :globe)),
                  tag.span(t("character_creation.origin"), class: "ds-visually-hidden"),
                  " ",
                  @universe.name ])
    end
  end
end
