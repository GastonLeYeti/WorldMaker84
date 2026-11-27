module Rules
  # Reference computation of the characteristics of a character sheet:
  # final value = 10 + race modifier + job modifier + spread points, with the
  # decomposition kept for display. No ceiling. The three skills come with
  # their origin. Pure: it reads only the readers of the objects it is given
  # and never touches the database (the client preview is never the source of
  # truth, the server computes it).
  #
  #   Rules::CharacterSheet.call(race: race, job: job, points: { dexterity: 2 })
  #   Rules::CharacterSheet.modifier(15) # => 2
  module CharacterSheet
    BASE = 10
    CHARACTERISTICS = %i[strength dexterity constitution intelligence wisdom charisma].freeze

    Result = Data.define(:characteristics, :skills)

    module_function

    # +points+ is keyed by characteristic symbol (a missing key counts as 0).
    def call(race:, job:, points: {}, bonus_skill: nil)
      Result.new(characteristics: CHARACTERISTICS.index_with { |key| characteristic(key, race, job, points) },
                 skills: skills(race, job, bonus_skill))
    end

    # (score - 10) / 2, rounded down (Integer division floors, negatives too).
    def modifier(score)
      (score - BASE).div(2)
    end

    # Max hit points: maximum of the hit die ("d8" => 8) + 2 x Constitution modifier.
    def max_hit_points(hit_die:, constitution_modifier:)
      Integer(hit_die.delete_prefix("d")) + (2 * constitution_modifier)
    end

    def characteristic(key, race, job, points)
      race_part = race.public_send(:"#{key}_modifier")
      job_part = job.public_send(:"#{key}_modifier")
      spread = points.fetch(key, 0)
      total = BASE + race_part + job_part + spread
      { base: BASE, race: race_part, job: job_part, points: spread, total: total, modifier: modifier(total) }
    end

    # Name comparison key of a skill: case, leading/trailing spaces and accents
    # are ignored ("  Pérception " and "perception" are the same skill).
    def skill_key(name)
      name.to_s.unicode_normalize(:nfd).gsub(/\p{Mn}/, "").downcase.gsub(/\A[[:space:]]+|[[:space:]]+\z/, "")
    end

    # True when the bonus skill name equals the racial or the job skill name
    # of the sheet ("already acquired"). The case race = job is not decided.
    def already_acquired?(bonus_skill_name, race:, job:)
      acquired_origin(bonus_skill_name, race: race, job: job).present?
    end

    # :racial or :job when the skill name equals the racial / the job skill
    # (same comparison), nil otherwise. When both match, the case is not
    # decided: :racial is reported, the skill is unavailable either way.
    def acquired_origin(bonus_skill_name, race:, job:)
      key = skill_key(bonus_skill_name)
      return :racial if skill_key(race.own_skill) == key

      :job if skill_key(job.own_skill) == key
    end

    def skills(race, job, bonus_skill)
      list = [ { name: race.own_skill, origin: :racial }, { name: job.own_skill, origin: :job } ]
      list << { name: bonus_skill.name, origin: :bonus } if bonus_skill
      list
    end
  end
end
