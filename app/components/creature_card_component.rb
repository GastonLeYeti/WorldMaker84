# Card of a creature of the referential: name, rarity, six characteristics
# (1 to 30), hit points (1 to 999) and behaviour (280 characters at most). A
# creature hidden from the players carries the secret badge, and a copy edited
# in a party says so. The figures are the stored attributes, written as-is.
class CreatureCardComponent < ViewComponent::Base
  KEYS = ModifierEditorComponent::KEYS

  Creature = Data.define(:name, :rarity, :characteristics, :hp, :behavior, :hidden, :modified_copy) do
    def initialize(hidden: false, modified_copy: false, **rest) = super
  end

  def initialize(creature:, scope: nil)
    @creature = creature
    @scope = scope
    super()
  end

  attr_reader :creature

  def title_id = [ "creature", @scope, creature.name.parameterize ].compact.join("-")

  def characteristic(key) = t("character_creation.characteristics.#{key}")
end
