# Segmented control: one selected segment, announced with aria-pressed. The
# `segmented` Stimulus controller moves the selection; the server owns any
# meaning attached to it. With `field:` (a form field name), each segment is a
# submit button carrying that field and its value, so that the control works
# inside a form without JavaScript.
class SegmentedComponent < ViewComponent::Base
  # options: array of [value, label] pairs.
  def initialize(label:, options:, selected:, disabled: false, field: nil)
    @label = label
    @options = options
    @selected = selected
    @disabled = disabled
    @field = field
    super()
  end

  def call
    tag.div(role: "group", "aria-label": @label, class: classes, data: { controller: "segmented" }) do
      safe_join([ indicator, *@options.map { |value, text| segment(value, text) } ])
    end
  end

  private

  def classes
    class_names("ds-segmented", "ds-segmented--disabled": @disabled)
  end

  # The sliding pill behind the active segment: decoration only.
  def indicator
    tag.span(class: "ds-segmented__indicator", "aria-hidden": "true", data: { segmented_target: "indicator" })
  end

  def segment(value, text)
    tag.button(text, type: (@field ? "submit" : "button"), name: @field, value: (value if @field),
               class: "ds-segmented__segment", disabled: @disabled,
               "aria-pressed": (value == @selected).to_s,
               data: { value: value, action: "segmented#select" })
  end
end
