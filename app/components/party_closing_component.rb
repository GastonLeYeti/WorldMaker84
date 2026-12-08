# "Fermer la partie" control of the game master: the danger button and the
# confirmation popup where the name of the party is typed again. The server
# decides everything (rights, status, exact name); the popup only posts the
# form to the closing action and shows the refusal it answers. Rendered only
# for the game master of a ready, not closed party (the caller checks).
class PartyClosingComponent < ViewComponent::Base
  include Rails.application.routes.url_helpers

  CONSEQUENCES = %w[archive tv sessions mail].freeze

  def initialize(party:)
    @party = party
    super()
  end

  attr_reader :party

  def title_id = "party-close-title-#{party.id}"

  def field_id = "party-close-name-#{party.id}"

  def alert_id = "party-close-alert-#{party.id}"
end
