# Static 28 px pill. Interactive chips belong to the screens that need them.
class ChipComponent < ViewComponent::Base
  TONES = %i[neutral accent success danger].freeze

  def initialize(tone: :neutral)
    raise ArgumentError, "unknown tone #{tone.inspect}" unless TONES.include?(tone)

    @tone = tone
    super()
  end

  def call
    tag.span(content, class: class_names("ds-chip", "ds-chip--#{@tone}": @tone != :neutral))
  end
end
