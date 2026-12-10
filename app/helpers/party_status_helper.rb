# Display of the generation status of a party.
module PartyStatusHelper
  STATUS_TONES = { "generating" => :accent, "ready" => :success, "failed" => :danger }.freeze

  # Status badge of +party+: the French label and the tone of its status. The
  # word carries the meaning, the tone only reinforces it.
  def party_status_badge(party)
    render(StatusBadgeComponent.new(tone: STATUS_TONES.fetch(party.status))) { party.status_label }
  end
end
