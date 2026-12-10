# Persistent bar of a party (docs/design-system-worldmaker84.md, section 4): the
# way back to the parties, the name of the party with its status, the tabs of
# the contextual role (TabRailComponent) and the table tools.
#
# The bar only displays: which tabs exist and who may open them is decided by
# the server (TabRegistry, PartyShellController).
class PartyBarComponent < ViewComponent::Base
  def initialize(party:, role:, active: nil, combat_mode: false)
    @party = party
    @role = role.to_s
    @active = active
    @combat_mode = combat_mode
    super()
  end

  attr_reader :party, :role, :active, :combat_mode

  def back_path = helpers.dashboard_path

  # Only the game master pairs the table screen.
  def table_screen_path = (role == "gm" ? helpers.tv_link_path(party_id: party.id) : nil)
end
