# Bookmark rail of the party shell: one icon tab per entry of TabRegistry for
# the contextual role, the active tab as a filled pill, the label shown on
# hover and on keyboard focus (it is also the accessible name).
#
# - `delivered_only: true` (real parties) keeps the tabs whose page exists, so
#   that no tab leads nowhere; `false` (demonstration) keeps them all.
# - Combat is never hidden from a game master: outside combat mode it is
#   rendered disabled (`aria-disabled`, no link).
# - Tabs of a party link to their page and target the content frame of the shell.
class TabRailComponent < ViewComponent::Base
  # Id of the turbo-frame that wraps the content of a tab in the party_shell
  # layout. The rail stays outside of it.
  CONTENT_FRAME = "party-shell-content".freeze

  def initialize(role:, party: nil, active: nil, combat_mode: false, delivered_only: true)
    @role = role.to_s
    @party = party
    @active = active&.to_sym
    @combat_mode = combat_mode ? true : false
    @delivered_only = delivered_only
    super()
  end

  attr_reader :role, :combat_mode

  # Tabs to draw, in order, with a :separator between two groups.
  def items
    previous_group = nil
    tabs.flat_map do |tab|
      separator = previous_group && previous_group != tab.group
      previous_group = tab.group
      separator ? [ :separator, tab ] : [ tab ]
    end
  end

  def active?(tab) = tab.key == @active

  def disabled?(tab) = tab.key == :combat && !@combat_mode

  # Link target of an enabled tab, nil when it opens no page (disabled, page not
  # delivered, or no party to open it in).
  def href_for(tab)
    return nil if disabled?(tab) || @party.nil?

    tab.path_for(@party)
  end

  def tab_classes(tab)
    class_names("ds-tab-rail__tab", "ds-tab-rail__tab--#{tab.color}",
                "ds-tab-rail__tab--active": active?(tab), "ds-tab-rail__tab--disabled": disabled?(tab))
  end

  private

  def tabs
    tabs = TabRegistry.tabs_for(@role)
    @delivered_only ? tabs.select(&:delivered?) : tabs
  end
end
