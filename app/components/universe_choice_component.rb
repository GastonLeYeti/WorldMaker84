# One universe choice of the party creation (step « Univers »): a native submit
# button of the GET form (name = universe_id, value = the universe id or
# "blank"), its state in aria-pressed. It shows a monogram (decorative), the
# name and, when given, a line of counts. Everything comes from the caller:
# the browser computes nothing.
class UniverseChoiceComponent < ViewComponent::Base
  # +value+: universe id or "blank". +monogram+: short decorative sigil.
  # +detail+: already translated line (counts), nil for none.
  def initialize(value:, name:, selected:, monogram:, detail: nil, compact: false)
    @value = value
    @name = name
    @selected = selected
    @monogram = monogram
    @detail = detail
    @compact = compact
    super()
  end

  attr_reader :name, :monogram, :detail

  def selected? = @selected

  def button_options
    { type: "submit", name: "universe_id", value: @value, "aria-pressed": @selected.to_s,
      class: class_names("universe-choice", "universe-choice--compact": @compact, "universe-choice--blank": @value.to_s == "blank") }
  end
end
