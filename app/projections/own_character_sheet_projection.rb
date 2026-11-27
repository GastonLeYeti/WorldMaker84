# Allow-list projection of a player's own sheet ("Ma fiche"): race and job
# names, the six characteristics with their decomposition, the three skills
# with their origin and the max hit points. Every derived value is computed by
# Rules::CharacterSheet. No identifier, account reference or e-mail is part of
# it; adding an entry is a deliberate, reviewed decision.
class OwnCharacterSheetProjection
  DECOMPOSITION = %i[base race job points total modifier].freeze

  # Projects +character+ (Hash), or nil when the player has no sheet yet.
  def self.call(character)
    return if character.nil?

    sheet = Rules::CharacterSheet.call(race: character.race, job: character.job, bonus_skill: character.bonus_skill,
                                       points: Rules::CharacterSheet::CHARACTERISTICS.index_with { |key| character[:"#{key}_points"].to_i })
    { race: { name: character.race.name },
      job: { name: character.job.name, hit_die: character.job.hit_die },
      characteristics: sheet.characteristics.transform_values { |value| value.slice(*DECOMPOSITION) },
      skills: sheet.skills.map { |skill| { name: skill[:name], origin: skill[:origin] } },
      max_hit_points: character.max_hit_points }
  end
end
