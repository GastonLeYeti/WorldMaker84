# Decomposed characteristic tile of the sheet preview: name, big total,
# derived modifier, then the terms Base · Race · Job · Points (null terms stay
# visible). Every figure comes from Rules::CharacterSheet; nothing is
# computed here. Without allocation the tile is read-only (the sheet, the
# game master's sheets), with a +secret+ badge when only the game master sees
# it. With an +allocation+ (step 3) the tile is a GET form with a
# « − » and a « + » button: each one submits the new number of points of the
# characteristic (so it works without JavaScript) and the server decides.
class CharacteristicTileComponent < ViewComponent::Base
  TERMS = %i[base race job points].freeze

  # +url+: the screen; +fields+: hidden fields of the choices and the other
  # points; +points+: points of this characteristic; +can_add+ / +can_remove+:
  # whether the controls can act (decided by the caller from the budget).
  Allocation = Data.define(:url, :fields, :points, :can_add, :can_remove)

  # +key+: characteristic symbol; +values+: one entry of Rules::CharacterSheet::Result#characteristics.
  def initialize(key:, values:, allocation: nil, secret: false)
    @key = key
    @values = values
    @allocation = allocation
    @secret = secret
    super()
  end

  attr_reader :key

  # Read-only tile of a sheet seen by the game master: the secret badge marks a
  # figure the players do not see.
  def secret? = @secret

  def malus? = @values.fetch(:modifier).negative?

  def name = t("character_creation.characteristics.#{key}")

  def total = @values.fetch(:total)

  def modifier = SignedNumber.call(@values.fetch(:modifier))

  # [label, text] of each term; the base is unsigned, the others signed.
  def terms
    TERMS.map do |term|
      value = @values.fetch(term)
      [ t("character_creation.breakdown.#{term}"), term == :base ? value.to_s : SignedNumber.call(value) ]
    end
  end
end
