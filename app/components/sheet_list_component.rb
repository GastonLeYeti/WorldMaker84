# Compact list of the sheets of the table, the default view of the game master
# (decision 5): one line per character, to watch hit points at a glance. The
# figures and the hit point state come from the server (VitalsCardComponent::Summary).
class SheetListComponent < ViewComponent::Base
  def initialize(summaries:)
    @summaries = summaries
    super()
  end

  attr_reader :summaries

  def initiative(summary) = SignedNumber.call(summary.initiative)

  def state_label(summary) = t("library_sheet.vitals.state.#{summary.hp_state}")

  def state_tone(summary) = VitalsCardComponent::STATE_TONES.fetch(summary.hp_state)
end
