# Status badge: the state of an object (ready, generating, failed): an 8 px dot
# and a 12 px label. A category or a label belongs to ChipComponent; both share
# the tone vocabulary below. The word carries the meaning, the colour only
# reinforces it.
class StatusBadgeComponent < ViewComponent::Base
  TONES = ChipComponent::TONES

  def initialize(tone: :neutral)
    raise ArgumentError, "unknown tone #{tone.inspect}" unless TONES.include?(tone)

    @tone = tone
    super()
  end

  def call
    tag.span(content, class: class_names("ds-status-badge", "ds-status-badge--#{@tone}": @tone != :neutral))
  end
end
