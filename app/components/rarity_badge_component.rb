# Rarity of an object or a creature: common, uncommon, rare, epic, legendary.
# One hue per level (--rarity-*, both themes), never alone: the word and a
# stroke pictogram of a distinct shape always carry the meaning. A category,
# not an action: the accent magenta stays the colour of the action.
class RarityBadgeComponent < ViewComponent::Base
  LEVELS = %i[common uncommon rare epic legendary].freeze

  def initialize(level:)
    level = level.to_s.to_sym
    raise ArgumentError, "unknown rarity #{level.inspect}" unless LEVELS.include?(level)

    @level = level
    super()
  end

  attr_reader :level

  def call
    tag.span(class: "ds-rarity-badge ds-rarity-badge--#{level}") do
      safe_join([ render(IconComponent.new(name: :"rarity_#{level}")), tag.span(t("rarity.#{level}")) ])
    end
  end
end
