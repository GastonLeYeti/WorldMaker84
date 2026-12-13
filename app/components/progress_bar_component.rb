# Bar of a bounded quantity (hit points). The figures come from the server,
# the state too (wounded, critical, down: decision 14, computed server-side):
# the bar only draws them. The tone reinforces the state, which the caller
# also writes in words next to it. Always a real progressbar with its name.
class ProgressBarComponent < ViewComponent::Base
  STATES = %i[normal wounded critical down].freeze

  # +label+: the accessible name, "Points de vie : 12 sur 20" for instance.
  def initialize(value:, max:, label: nil, state: :normal)
    raise ArgumentError, "unknown state #{state.inspect}" unless STATES.include?(state)
    raise ArgumentError, "max must be positive" unless max.to_i.positive?

    @value = value.to_i.clamp(0, max.to_i)
    @max = max.to_i
    @state = state
    @label = label || I18n.t("library_sheet.progress.hp", value: @value, max: @max)
    super()
  end

  def call
    tag.div(class: class_names("ds-progress", "ds-progress--#{@state}": @state != :normal), role: "progressbar",
            "aria-label": @label, "aria-valuemin": 0, "aria-valuemax": @max, "aria-valuenow": @value,
            "aria-valuetext": @label) do
      tag.span(class: "ds-progress__fill", style: "inline-size: #{(@value * 100.0 / @max).round(2)}%")
    end
  end
end
