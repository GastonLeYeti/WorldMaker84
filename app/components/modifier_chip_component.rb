# Modifier chip of a race or a job: "<Characteristic> +3" (bonus) or
# "<Characteristic> −1" (malus). A null modifier is not shown as a chip. The
# sign is written in the text, the colour only reinforces it.
class ModifierChipComponent < ViewComponent::Base
  def initialize(label:, value:)
    @label = label
    @value = value
    super()
  end

  def render? = !@value.zero?

  def call
    tag.span("#{@label} #{SignedNumber.call(@value)}", class: class_names("ds-chip", "ds-chip--bonus": @value.positive?, "ds-chip--malus": @value.negative?))
  end
end
