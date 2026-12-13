# Editor of the six modifiers of a race or a job: six distinct number fields,
# one per characteristic, never a single one. When the entry is already used,
# the game master is warned before saving that « N fiches seront recalculées »
# (decision 18); the server does the recalculation. Field errors come from the
# server, one per characteristic.
class ModifierEditorComponent < ViewComponent::Base
  KEYS = %i[strength dexterity constitution intelligence wisdom charisma].freeze

  # +values+: { strength: 3, ... }; +errors+: { dexterity: "..." };
  # +recalculated_count+: sheets that use the entry; +scope+: id prefix.
  def initialize(name:, values:, url:, recalculated_count: 0, errors: {}, scope: "modifiers")
    @name = name
    @values = values
    @url = url
    @recalculated_count = recalculated_count.to_i
    @errors = errors
    @scope = scope
    super()
  end

  def characteristic(key) = t("character_creation.characteristics.#{key}")

  def warning? = @recalculated_count.positive?
end
