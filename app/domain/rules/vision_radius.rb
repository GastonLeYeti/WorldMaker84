module Rules
  # Automatic vision radius of a player character, in cells:
  # max(1, BASE + skill bonus + item bonus + adjustment).
  #
  # - the skill bonus is +2, once, when the character has a "Vision" skill
  #   from any origin (bonus skill of the sheet, own skill of the race or of
  #   the job); otherwise 0;
  # - the item bonus is the signed total of the vision bonuses of the equipped
  #   items, given by the caller (never read from a request);
  # - the adjustment is the manual correction of the game master, from -10 to
  #   +10 (character.vision_adjustment): it adds to the automatic computation,
  #   it never replaces it;
  # - no characteristic changes the radius.
  #
  # "Vision" is recognised by name with the same comparison as the other skill
  # names (Rules::CharacterSheet.skill_key: case, surrounding spaces and
  # accents ignored), never by database id. Pure: it only reads the readers
  # of the character, its race, its job and its bonus skill.
  #
  #   Rules::VisionRadius.call(character: character, item_bonus: -1).radius
  module VisionRadius
    BASE = 4
    SKILL_BONUS = 2
    MINIMUM = 1
    VISION_KEY = "vision".freeze

    Result = Data.define(:radius, :base, :skill_bonus, :item_bonus, :adjustment)

    module_function

    def call(character:, item_bonus: 0)
      skill_bonus = vision_skill?(character) ? SKILL_BONUS : 0
      adjustment = character.vision_adjustment
      Result.new(radius: [ BASE + skill_bonus + item_bonus + adjustment, MINIMUM ].max,
                 base: BASE, skill_bonus: skill_bonus, item_bonus: item_bonus, adjustment: adjustment)
    end

    def vision_skill?(character)
      names = [ character.bonus_skill&.name, character.race&.own_skill, character.job&.own_skill ]
      names.any? { |name| Rules::CharacterSheet.skill_key(name) == VISION_KEY }
    end
  end
end
