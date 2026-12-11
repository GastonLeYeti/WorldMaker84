# Static 28 px pill: a category or a label (a role, a seed, a modifier). A
# state of an object belongs to StatusBadgeComponent; both share the tone
# vocabulary below. The word carries the meaning, the tone only reinforces it.
# Interactive chips belong to the screens that need them.
class ChipComponent < ViewComponent::Base
  TONES = %i[neutral accent success warning danger].freeze

  def initialize(tone: :neutral)
    raise ArgumentError, "unknown tone #{tone.inspect}" unless TONES.include?(tone)

    @tone = tone
    super()
  end

  def call
    tag.span(content, class: class_names("ds-chip", "ds-chip--#{@tone}": @tone != :neutral))
  end
end
