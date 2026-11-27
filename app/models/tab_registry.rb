# Declarative registry of the tabs of the party shell (docs/parcours-et-ecrans.md,
# "Principe de navigation"). One entry per tab and per audience: the label, the
# icon, the colour (suffix of a --color-tab-<name> token), the roles that see it
# and the page it opens.
#
# A tab whose `page` is nil is declared but not delivered: the rail of a real
# party leaves it out (no dead link, no placeholder tab), the demonstration page
# shows it. When the page of a tab ships, its ticket sets `page:` on the entry
# below: a callable `->(party) { path }`.
#
# The registry only describes what is displayed. Who may open a page is decided
# by the server: PartyShellController refuses a role outside `roles`.
class TabRegistry
  GROUP_ORDER = %i[play admin].freeze

  Entry = Data.define(:key, :icon, :color, :roles, :group, :label_override, :page) do
    # Interface label: the explicit one, else shell.tabs.<key> of the locale.
    def label
      label_override || I18n.t("shell.tabs.#{key}")
    end

    def delivered? = !page.nil?

    def visible_to?(role) = roles.include?(role.to_s.to_sym)

    # Path of the page of +party+, or nil when the page is not delivered.
    def path_for(party) = page&.call(party)
  end

  class << self
    # Appends an entry. Raises on a malformed declaration rather than shipping
    # a tab that cannot render.
    def register(key:, icon:, color:, roles:, group:, label: nil, page: nil)
      raise ArgumentError, "unknown tab group #{group.inspect}" unless GROUP_ORDER.include?(group)

      entries << Entry.new(key: key.to_sym, icon: icon.to_sym, color: color.to_sym, roles: roles.map(&:to_sym).freeze,
                           group: group, label_override: label, page: page)
    end

    # Entries visible to +role+ (symbol or string), in display order (game tabs
    # before administration tabs, registration order inside a group), delivered
    # or not.
    def tabs_for(role)
      entries.select { |entry| entry.visible_to?(role) }
             .each_with_index
             .sort_by { |entry, index| [ GROUP_ORDER.index(entry.group), index ] }
             .map(&:first)
    end

    # The entry declared for +key+ that +role+ sees, or nil.
    def find(key, role)
      tabs_for(role).find { |entry| entry.key == key.to_sym }
    end

    def snapshot = entries.dup

    def restore(snapshot)
      @entries = snapshot.dup
    end

    private

    def entries
      @entries ||= []
    end
  end

  # Built-in tabs, in registration order (the order of each rail follows from it).
  register(key: :map, icon: :map, color: :map, roles: %i[gm player], group: :play,
           page: ->(party) { "/parties/#{party.id}/carte" })
  register(key: :combat, icon: :swords, color: :combat, roles: %i[gm], group: :play)
  register(key: :sheets, icon: :sheets, color: :sheets, roles: %i[gm], group: :play)
  register(key: :my_sheet, icon: :person, color: :sheets, roles: %i[player], group: :play,
           page: ->(party) { "/parties/#{party.id}/ma-fiche" })
  register(key: :npcs_met, icon: :people, color: :npc, roles: %i[player], group: :play)
  register(key: :bible, icon: :book, color: :bible, roles: %i[player], group: :play)
  register(key: :dice, icon: :dice, color: :dice, roles: %i[gm player], group: :play)
  register(key: :npcs, icon: :people, color: :npc, roles: %i[gm], group: :admin)
  register(key: :weapons, icon: :weapon, color: :weapons, roles: %i[gm], group: :admin)
  register(key: :universe, icon: :globe, color: :universe, roles: %i[gm], group: :admin)
  register(key: :party, icon: :bookmark, color: :party, roles: %i[gm], group: :admin,
           page: ->(party) { "/parties/#{party.id}/partie-mj" })
  # The player has no administration group: the Partie tab belongs to the single group of its rail.
  register(key: :party, icon: :bookmark, color: :party, roles: %i[player], group: :play,
           page: ->(party) { "/parties/#{party.id}/partie" })
end
