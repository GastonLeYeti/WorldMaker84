# Persistent bar of a party (docs/design-system-worldmaker84.md, section 4): the
# way back to the parties, the name of the party with its status, the tabs of
# the contextual role (TabRailComponent), the presence of the table (stack of
# pawns, live through the presence island) and the table tools.
#
# The bar only displays: which tabs exist and who may open them is decided by
# the server (TabRegistry, PartyShellController).
class PartyBarComponent < ViewComponent::Base
  # +presence+: PartyPresence.snapshot of the party for the audience of the
  # viewer, nil to show no stack.
  def initialize(party:, role:, active: nil, combat_mode: false, presence: nil)
    @party = party
    @presence = presence
    @role = role.to_s
    @active = active
    @combat_mode = combat_mode
    super()
  end

  attr_reader :party, :role, :active, :combat_mode, :presence

  def players
    presence["members"].map { |member| PresenceStackComponent::Player.new(name: member["pseudo"], online: member["online"]) }
  end

  # Props of the live island. The "TV connectée" text is for the game master
  # only: a player never receives it, not even as a label.
  def island_props
    labels = t("library_tv.presence_stack").to_h
    labels = labels.except(:tv_connected) unless role == "gm"
    { partyId: party.id, role: role, labels: labels, initialPresence: presence }
  end

  def back_path = DashboardController::PATH

  # Only the game master pairs the table screen.
  def table_screen_path = (role == "gm" ? "/parties/#{party.id}/tv_link" : nil)
end
