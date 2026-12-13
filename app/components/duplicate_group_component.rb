# Group of same-name entries met when composing a universe. Two outcomes:
# merged (same mechanical identity: same modifiers, own skills, restrictions;
# the description is ignored) or kept side by side (they differ). The game
# master may rename a copy in the party universe (decision 20); a player sees
# the origin badges only, so +rename_url+ is nil on their side.
class DuplicateGroupComponent < ViewComponent::Base
  # +universe+: the source universe name; +detail+: what differs, for a copy kept aside.
  Copy = Data.define(:id, :universe, :detail) do
    def initialize(detail: nil, **rest) = super
  end

  def initialize(name:, copies:, merged:, rename_url: nil, scope: "duplicates")
    @name = name
    @copies = copies
    @merged = merged
    @rename_url = rename_url
    @scope = scope
    super()
  end

  attr_reader :name, :copies

  def merged? = @merged

  def renamable? = @rename_url.present? && !merged?

  def field_id(copy) = "#{@scope}-#{name.parameterize}-#{copy.id}"

  def rename_url(copy) = @rename_url.sub(":id", copy.id.to_s)
end
