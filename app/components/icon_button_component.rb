# Icon-only button: 44 x 44, and an accessible name is mandatory. Rendering
# without a label raises instead of shipping an unnamed control.
class IconButtonComponent < ViewComponent::Base
  def initialize(label:, icon:, type: "button", disabled: false, **html_options)
    raise ArgumentError, "an icon-only button requires an accessible label" if label.to_s.strip.empty?

    @label = label
    @icon = icon
    @type = type
    @disabled = disabled
    @html_options = html_options
    super()
  end

  def call
    tag.button(render(IconComponent.new(name: @icon)), type: @type, disabled: @disabled,
               class: "ds-icon-button", "aria-label": @label, **@html_options)
  end
end
