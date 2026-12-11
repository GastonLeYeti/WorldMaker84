# One exclusive choice among several (a universe, a race or a job, a skill): a
# native submit button of a GET form (name = +field+, value = +value+) whose
# state is aria-pressed, never colour alone: the selected tile also shows a
# check mark and a 2 px accent ring. A disabled tile (a skill already acquired)
# is struck through and states its reason in its own `note`, so a screen reader
# reads it with the name. Presentation only: the server decides what is
# chosen or acquired, the browser computes nothing.
#
# Variants set the layout only:
# - :row    one line (a skill);
# - :card   a card with a badge and details (a race, a job);
# - :media  a thumbnail beside (+wide+) or above (+compact+) the text (a universe).
class ChoiceTileComponent < ViewComponent::Base
  VARIANTS = %i[row card media].freeze

  renders_one :media
  renders_one :badge
  renders_many :details
  renders_one :note

  def initialize(variant:, name:, field:, value:, selected:, disabled: false, compact: false, blank: false)
    raise ArgumentError, "unknown variant #{variant.inspect}" unless VARIANTS.include?(variant)

    @variant = variant
    @name = name
    @field = field
    @value = value
    @selected = selected
    @disabled = disabled
    @compact = compact
    @blank = blank
    super()
  end

  attr_reader :name

  def selected? = @selected

  def button_options
    { type: "submit", name: @field, value: @value, disabled: @disabled, "aria-pressed": @selected.to_s,
      class: class_names("ds-choice", "ds-choice--#{@variant}", "ds-choice--compact": @compact, "ds-choice--blank": @blank,
                         "ds-choice--selected": @selected) }
  end
end
