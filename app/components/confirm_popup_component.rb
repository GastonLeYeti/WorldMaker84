# Confirmation of a definitive action on a party: the danger button that opens
# the popup, and the popup itself (cancel, delete, close). One component for
# the three confirmations: they differ only by their texts (locale scope
# parties.<action>), their route, an optional list of consequences and an
# optional field where the name of the party is typed again. The server decides
# everything (rights, status, exact name); the popup only posts the form and
# shows the refusal it answers (confirm-popup Stimulus controller).
#
# Locale keys read under the scope: button, dialog.{title, definitive, keep,
# confirm, network_error}, and for the optional parts dialog.consequences.<key>
# and dialog.label (%{name}).
class ConfirmPopupComponent < ViewComponent::Base
  include Rails.application.routes.url_helpers

  ACTIONS = {
    cancel: { path: :cancel_party_path },
    delete: { path: :delete_party_path },
    close: { path: :close_party_path, consequences: %w[archive tv sessions mail], confirm_name: true }
  }.freeze

  def self.for(action, party:, **popup_options)
    new(action: action, party: party, popup_options: popup_options, **ACTIONS.fetch(action.to_sym))
  end

  def initialize(action:, party:, path:, consequences: [], confirm_name: false, popup_options: {})
    @action = action.to_sym
    @party = party
    @path = path
    @consequences = consequences
    @confirm_name = confirm_name
    @popup_options = popup_options
    super()
  end

  # +popup_options+: attributes of the <dialog> (a catalogue shows it open).
  attr_reader :party, :consequences, :popup_options

  def confirm_name? = @confirm_name

  def form_path = public_send(@path, party)

  def title_id = "confirm-#{@action}-title-#{party.id}"

  def field_id = "confirm-#{@action}-name-#{party.id}"

  def alert_id = "confirm-#{@action}-alert-#{party.id}"

  def text(key, **options) = t("parties.#{@action}.#{key}", **options)
end
