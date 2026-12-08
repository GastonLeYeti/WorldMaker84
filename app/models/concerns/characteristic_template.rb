# Mechanical schema shared by Race and Job: a name, a free-text own skill
# (distinct from the global Skill pool) and one signed Integer modifier per
# fixed characteristic, 0 by default. Modifiers never target a skill.
module CharacteristicTemplate
  extend ActiveSupport::Concern

  # The six fixed characteristics of the engine, in sheet order.
  MODIFIER_COLUMNS = %i[strength_modifier dexterity_modifier constitution_modifier
                        intelligence_modifier wisdom_modifier charisma_modifier].freeze

  # Technical bounds of the PostgreSQL integer columns, so an out of range
  # value is a validation error rather than a RangeError on save. No game
  # range is set by the documents, so none is invented here.
  MODIFIER_RANGE = (-(2**31))..((2**31) - 1)

  included do
    belongs_to :universe
    belongs_to :source_universe, class_name: "Universe", optional: true

    validates :name, :own_skill, presence: true
    validates(*MODIFIER_COLUMNS, numericality: { only_integer: true, in: MODIFIER_RANGE })
  end
end
