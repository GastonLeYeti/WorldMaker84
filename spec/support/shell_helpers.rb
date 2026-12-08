# Helpers of the TabRail / party shell acceptance specs.
#
# Contract asked of the developer (stated in the ticket comment; names fixed by the acceptance specs):
#
# 1. Registry: `TabRegistry` (app/models/tab_registry.rb), declarative.
#    - `TabRegistry.register(key:, icon:, color:, roles:, group:, label: nil, page: nil)`
#      appends an entry; `key` Symbol; `icon` a name known to IconComponent;
#      `color` the suffix of a `--color-tab-<color>` token; `roles` an array of
#      PartyMembership role keys (`:gm`, `:player`); `group` `:play` or `:admin`;
#      `label` optional literal (default: I18n `shell.tabs.<key>`); `page` nil
#      (page not delivered) or a callable `->(party) { path }`.
#    - `TabRegistry.tabs_for(role)` -> the entries visible to the role, in display
#      order, delivered or not; each entry answers `key`, `label`, `icon`, `color`,
#      `roles`, `group`, `page`.
#    - `TabRegistry.snapshot` / `TabRegistry.restore(snapshot)` save and restore the
#      entries (the suite registers its own test tabs and puts the registry back).
#    - Built-in entries, in order. gm: map, combat, sheets, dice (group play) then
#      npcs, weapons, universe, party (group admin). player: map, my_sheet,
#      npcs_met, bible, dice, party. Labels: locale keys `shell.tabs.<key>` in
#      config/locales/fr.yml (Carte, Combat, Fiches, Dés, PNJ, Armes, Univers,
#      Partie; Ma fiche, PNJ rencontrés, Bible).
# 2. Component: `TabRailComponent.new(role:, party: nil, active: nil, combat_mode: false,
#    delivered_only: true)`. Root `nav[data-tab-rail][data-role][data-combat-mode]`
#    (`data-role` = "gm" / "player", `data-combat-mode` = "true" / "false"); one
#    `[data-tab-key]` element per tab (an `a[href]` or a `button`; the disabled
#    Combat tab carries `aria-disabled="true"` and no href); the active tab alone
#    has `aria-current="page"`; the icon is an `svg[aria-hidden=true]`; the group
#    separator is an element `[data-tab-separator]`; the accessible name is the
#    label (aria-label, or the text of the tab without its decorative nodes).
#    `delivered_only: true` (default, real parties) keeps the entries whose `page`
#    is set; `false` (demonstration) keeps them all.
# 3. Shell: `PartyShellController < ApplicationController` (app/controllers),
#    includes PartyScoped, renders in the layout `party_shell`
#    (app/views/layouts/party_shell.html.erb). A page controller declares its
#    registry entry with the class macro `shell_tab :key`; the role gate follows
#    from the entry's `roles` (a role outside them is refused like an unknown
#    resource: 404, nothing of the page). `combat_mode?` is a method of the
#    controller, false by default (the layout hands it to the rail).
#    In a real party, the tabs that have a link carry `data-turbo-frame` = the id of
#    the single `turbo-frame` that wraps the content of the tab in the layout; the
#    rail itself stays outside that frame.
# 4. Demonstration page: GET /design-system holds one TabRailComponent per case:
#    gm with combat_mode false, gm with combat_mode true, player (all entries,
#    delivered or not).
module ShellHelpers
  GM_KEYS = %w[map combat sheets dice npcs weapons universe party].freeze
  PLAYER_KEYS = %w[map my_sheet npcs_met bible dice party].freeze
  GM_ONLY_KEYS = %w[combat sheets npcs weapons universe probe_gm_only probe_unshipped].freeze

  def doc = Nokogiri::HTML(response.body)

  def rails = doc.css("[data-tab-rail]")

  def rail_for(role, combat_mode: nil)
    selector = "[data-tab-rail][data-role='#{role}']"
    selector += "[data-combat-mode='#{combat_mode}']" unless combat_mode.nil?
    doc.css(selector).first
  end

  # Tab keys and separators of a rail, in document order.
  def rail_sequence(rail)
    rail.css("[data-tab-key], [data-tab-separator]").map { |node| node["data-tab-separator"] ? :separator : node["data-tab-key"] }
  end

  def tab_nodes(rail) = rail.css("[data-tab-key]")

  def tab_node(rail, key) = rail.at_css("[data-tab-key='#{key}']")

  # Accessible name of a tab: aria-label, else its text without decorative nodes.
  def accessible_name(node)
    return node["aria-label"].squish if node["aria-label"].present?

    copy = node.dup
    copy.css("[aria-hidden=true], svg").each(&:remove)
    copy.text.squish
  end

  def render_rail(**options)
    Nokogiri::HTML.fragment(ApplicationController.render(TabRailComponent.new(**options), layout: false))
  end

  def registered_probe_tabs
    TabRegistry.register(key: :probe_open, icon: :lock, color: :map, roles: %i[gm player], group: :play,
                         label: "Probe open", page: ->(party) { "/parties/#{party.id}/probe_open" })
    TabRegistry.register(key: :probe_gm_only, icon: :lock, color: :sheets, roles: %i[gm], group: :admin,
                         label: "Probe GM only", page: ->(party) { "/parties/#{party.id}/probe_gm_only" })
    TabRegistry.register(key: :probe_unshipped, icon: :lock, color: :npc, roles: %i[gm], group: :admin,
                         label: "Probe unshipped", page: nil)
  end

  # Test pages under a party, attached to the registry and to the shell layout
  # as a real tab page will be, and routes drawn for them (reloaded afterwards).
  def define_shell_probe_pages
    stub_const("ShellProbeOpenController", probe_page_class(:probe_open, "PROBE-OPEN-CONTENT"))
    stub_const("ShellProbeGmOnlyController", probe_page_class(:probe_gm_only, "PROBE-GM-ONLY-CONTENT"))
    with_design_system = defined?(DesignSystemController)
    Rails.application.routes.draw do
      devise_for :users
      get "up" => "rails/health#show"
      get "design-system", to: "design_system#show" if with_design_system
      scope "/parties/:party_id" do
        get "probe_open", to: "shell_probe_open#show"
        get "probe_gm_only", to: "shell_probe_gm_only#show"
      end
    end
  end

  def probe_page_class(key, content)
    Class.new(PartyShellController) do
      shell_tab key

      define_method(:show) { render html: content.html_safe, layout: true }
    end
  end
end
