# "Supprimer la partie" control of the game master: the danger button and a
# simple confirmation popup (no name to type again). The server decides
# everything (rights, status "failed"); the popup only posts the form to the
# deletion action and shows the refusal it answers. Rendered only for the game
# master of a failed party (the caller checks). The confirmation form is driven
# by the same Stimulus controller as the cancellation popup.
class PartyDeletionComponent < ViewComponent::Base
  include Rails.application.routes.url_helpers

  def initialize(party:)
    @party = party
    super()
  end

  attr_reader :party

  def title_id = "party-delete-title-#{party.id}"

  def alert_id = "party-delete-alert-#{party.id}"
end
