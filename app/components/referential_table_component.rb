# Sortable list of a referential (races and jobs by default; weapons with
# kind: :weapon) with the
# editor of the selected entry right under it. A table, so the columns are
# announced; the header of a sortable column is a link (the server sorts).
# Loading, empty and error states reuse the shared state components. Usage is
# the number of sheets of the current party that use the entry (decision 24).
class ReferentialTableComponent < ViewComponent::Base
  renders_one :editor

  # +modifiers+: [[label, value], ...] already ordered; +usage+: sheets of this party.
  Row = Data.define(:name, :modifiers, :own_skill, :usage, :selected, :edit_url) do
    def initialize(selected: false, edit_url: nil, **rest) = super
  end

  # Row of the weapons variant: rarity, damage and the restriction by race and
  # job (OR rule, written by a RestrictionBadgeComponent).
  WeaponRow = Data.define(:name, :rarity, :damage, :races, :jobs, :selected, :edit_url) do
    def initialize(races: [], jobs: [], selected: false, edit_url: nil, **rest) = super
  end

  KINDS = %i[standard weapon].freeze
  COLUMNS = { standard: %i[name modifiers own_skill usage], weapon: %i[name rarity damage restriction] }.freeze

  # +kind+: :standard (modifiers, own skill, usage) or :weapon (rarity, damage, restriction).
  # +sort+: current column key; +sort_urls+: { name: url, usage: url } (nil = not sortable).
  def initialize(rows:, caption:, state: :ready, sort: nil, sort_urls: {}, retry_url: nil, kind: :standard)
    raise ArgumentError, "unknown kind #{kind.inspect}" unless KINDS.include?(kind)

    @kind = kind
    @rows = rows
    @caption = caption
    @state = state
    @sort = sort
    @sort_urls = sort_urls
    @retry_url = retry_url
    super()
  end

  attr_reader :rows, :caption, :state

  def columns = COLUMNS.fetch(@kind)

  def column_label(key) = t("library_sheet.referential.#{@kind == :weapon ? "weapon_columns" : "columns"}.#{key}")

  def sorted?(key) = @sort == key

  def sort_url(key) = @sort_urls[key]

  def usage_text(count)
    count.zero? ? t("library_sheet.referential.usage_none") : t("library_sheet.referential.usage", count: count)
  end
end
