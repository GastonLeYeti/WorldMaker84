# Status badge: an 8 px dot and a 12 px label. The word carries the meaning,
# the colour only reinforces it.
class StatusBadgeComponent < ViewComponent::Base
  TONES = %i[muted accent success danger].freeze

  def initialize(tone: :muted)
    raise ArgumentError, "unknown tone #{tone.inspect}" unless TONES.include?(tone)

    @tone = tone
    super()
  end

  def call
    tag.span(content, class: class_names("ds-status-badge", "ds-status-badge--#{@tone}": @tone != :muted))
  end
end
