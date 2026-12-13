# Vital figures of a character: name, race · job, hit points with their bar,
# defense and initiative. Every figure and the hit point state (wounded at 50 %
# or less, critical at 25 % or less, down at 0: decision 14) are computed by
# the server and handed over in a Summary; nothing is derived here. The state
# is written in words, the bar tone only reinforces it.
class VitalsCardComponent < ViewComponent::Base
  STATE_TONES = { wounded: :warning, critical: :danger, down: :danger }.freeze

  # +hp_state+: :normal, :wounded, :critical or :down.
  # +initiative+: the signed bonus the server hands over (d20 + Dexterity).
  Summary = Data.define(:name, :subtitle, :hp, :hp_max, :hp_state, :defense, :initiative) do
    def initialize(hp_state: :normal, **rest) = super
  end

  def initialize(summary:, scope: nil)
    @summary = summary
    @scope = scope
    super()
  end

  attr_reader :summary

  def state? = summary.hp_state != :normal

  def state_label = t("library_sheet.vitals.state.#{summary.hp_state}")

  def state_tone = STATE_TONES.fetch(summary.hp_state)

  def initiative = SignedNumber.call(summary.initiative)

  def title_id = [ "vitals", @scope, summary.name.parameterize ].compact.join("-")
end
