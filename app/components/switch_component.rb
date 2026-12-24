# Switch: a real checkbox (visually hidden, still focusable) linked to its
# label by for/id; the track and the thumb are drawn by CSS from its state.
# `value` is the value sent when checked; other options (data attributes) go
# to the checkbox.
class SwitchComponent < ViewComponent::Base
  def initialize(name:, label:, id: nil, checked: false, disabled: false, value: nil, **input_options)
    @value = value
    @input_options = input_options
    @name = name
    @label = label
    @id = id || "switch-#{name}"
    @checked = checked
    @disabled = disabled
    super()
  end

  def call
    tag.div(class: "ds-switch") do
      safe_join([
        tag.input(type: "checkbox", id: @id, name: @name, value: @value, checked: @checked, disabled: @disabled,
                  class: "ds-switch__input ds-visually-hidden", **@input_options),
        tag.label(for: @id, class: "ds-switch__label") do
          safe_join([ tag.span(class: "ds-switch__track", "aria-hidden": "true"), @label ])
        end
      ])
    end
  end
end
