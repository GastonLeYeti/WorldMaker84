# "Annuler la partie" control of the game master: the danger button and a simple
# confirmation popup (no name to type again). The server decides everything
# (rights, status "generating"); the popup only posts the form to the
# cancellation action and shows the refusal it answers. Rendered only for the
# game master of a party being generated (the caller checks).
class PartyCancellationComponent < ViewComponent::Base
  include Rails.application.routes.url_helpers

  def initialize(party:)
    @party = party
    super()
  end

  attr_reader :party

  def title_id = "party-cancel-title-#{party.id}"

  def alert_id = "party-cancel-alert-#{party.id}"
end
