# Text input with its <label> above, linked by for/id. The hint and the error,
# when present, are announced with the input (aria-describedby); an error also
# sets aria-invalid. `label_aside` sits on the label line (a "forgotten
# password" link, for instance) and `trailing` inside the input, on its right
# (a show/hide button, 44 px, fits in the 48 px input). `described_by` adds the
# ids of other elements (a live preview, for instance) to the ones announced
# with the input. `multiline: true` renders a <textarea> (long free text, such
# as the pitch of a party) instead of an <input>; `type` is then ignored.
class FieldComponent < ViewComponent::Base
  renders_one :label_aside
  renders_one :trailing

  def initialize(name:, label:, id: nil, type: "text", value: nil, hint: nil, error: nil, described_by: nil, disabled: false, multiline: false,
                 **input_options)
    @name = name
    @label = label
    @id = id || "field-#{name}"
    @type = type
    @value = value
    @hint = hint
    @error = error
    @described_by = described_by
    @disabled = disabled
    @multiline = multiline
    @input_options = input_options
    super()
  end

  def call
    tag.div(class: "ds-field") do
      safe_join([ label_row, control, hint, error ].compact)
    end
  end

  private

  def label_row
    label = label_tag(@id, @label, class: "ds-field__label")
    return label unless label_aside?

    tag.div(class: "ds-field__label-row") { safe_join([ label, label_aside ]) }
  end

  def control
    return input unless trailing?

    tag.div(class: "ds-field__control") { safe_join([ input, trailing ]) }
  end

  def input
    return textarea if @multiline

    tag.input(**{ type: @type, value: @value }.merge(input_attributes))
  end

  # Rails' tag helper already writes a line break right after <textarea>,
  # which HTML parsers drop: a value starting with a line break stays intact,
  # and no extra blank line is added at each save.
  def textarea
    tag.textarea(@value, **input_attributes)
  end

  def input_attributes
    { id: @id, name: @name, disabled: @disabled,
      class: class_names("ds-field__input", "ds-field__input--trailing": trailing?, "ds-field__input--multiline": @multiline),
      "aria-describedby": describedby, "aria-invalid": (true if @error) }.merge(@input_options)
  end

  def describedby
    ids = [ (hint_id if @hint), (error_id if @error), @described_by ].compact
    ids.join(" ").presence
  end

  def hint
    tag.p(@hint, id: hint_id, class: "ds-field__hint") if @hint
  end

  def error
    tag.p(@error, id: error_id, class: "ds-field__error") if @error
  end

  def hint_id = "#{@id}-hint"

  def error_id = "#{@id}-error"
end
