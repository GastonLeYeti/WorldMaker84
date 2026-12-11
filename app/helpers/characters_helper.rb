# Navigation of the sheet creation screen (steps race, job, characteristics, bonus skill).
# The choices and the spread points travel in the query string; only the
# records the controller found in the universe of the party and the points it
# validated are used, never the raw parameters.
module CharactersHelper
  STEP_KEYS = { 1 => "race", 2 => "job", 3 => "characteristics", 4 => "bonus_skill" }.freeze

  # Non-null modifiers of a race or a job as [characteristic label, value], in sheet order.
  def template_modifiers(record)
    Rules::CharacterSheet::CHARACTERISTICS.filter_map do |key|
      value = record.public_send(:"#{key}_modifier")
      [ t("character_creation.characteristics.#{key}"), value ] unless value.zero?
    end
  end

  # Path of a step of the screen, carrying the current choices and points.
  def step_path(number)
    new_character_path(party, step: number, race_id: @race&.id, job_id: @job&.id, points: spread_points_query, bonus_skill_id: @bonus_skill&.id,
                         name: @name.presence)
  end

  # { characteristic => points } of the non-zero points, as they travel in the query.
  def spread_points_query(except: nil)
    @points.reject { |key, value| value.zero? || key == except }.presence
  end

  # Hidden fields carrying the choices of the other steps and the points of
  # the characteristics other than +except+.
  def carried_fields(except_points: nil, race: true, job: true)
    fields = []
    fields << hidden_field_tag(:name, @name, id: nil) if @name.present?
    fields << hidden_field_tag(:race_id, @race.id, id: nil) if race && @race
    fields << hidden_field_tag(:job_id, @job.id, id: nil) if job && @job
    (spread_points_query(except: except_points) || {}).each { |key, value| fields << hidden_field_tag("points[#{key}]", value, id: nil) }
    safe_join(fields)
  end

  # { step number => path } of the steps already reachable: the race step
  # always, the job step once a race is chosen, the characteristics step once
  # a job is chosen too, the bonus skill step once the six points are spread.
  def stepper_links
    links = { 1 => step_path(1) }
    links[2] = step_path(2) if @race
    links[3] = step_path(3) if @race && @job
    links[4] = step_path(4) if @race && @job && remaining_points.zero?
    links
  end

  # Points of the budget not spread yet.
  def remaining_points
    Character::TOTAL_POINTS - @points.values.sum
  end

  # Steps 1 and 2 lead on once their choice is made, step 3 once the six
  # points are spread; the last step has « Créer ma fiche » instead.
  def continue_enabled?
    case @step
    when 1 then @race.present?
    when 2 then @job.present?
    when 3 then remaining_points.zero?
    else false
    end
  end

  # The rule behind a disabled « Continuer », written next to it.
  def continue_note
    return if continue_enabled? || can_create?

    case @step
    when 1 then t("characters.new.continue_needs_race")
    when 3 then t("characters.new.characteristics.remaining", count: remaining_points)
    when 4 then t("characters.new.create_needs_bonus_skill")
    else t("characters.new.continue_needs_job")
    end
  end

  # The creation form exists only once a choosable bonus skill is chosen.
  def can_create? = @step == 4 && @bonus_skill.present?

  # Hidden fields of the creation form: the choices and the six points (zeros included).
  def creation_fields
    fields = [ hidden_field_tag(:race_id, @race.id, id: nil), hidden_field_tag(:job_id, @job.id, id: nil),
               hidden_field_tag(:bonus_skill_id, @bonus_skill.id, id: nil) ]
    @points.each { |key, value| fields << hidden_field_tag("points[#{key}]", value, id: nil) }
    safe_join(fields)
  end

  # :racial / :job when the pool skill is already acquired by the race / the job, else nil.
  def acquired_origin(skill)
    Rules::CharacterSheet.acquired_origin(skill.name, race: @race, job: @job)
  end

  # Allocation controls of the tile of +key+, from the validated points.
  def allocation_for(key)
    points = @points.fetch(key)
    CharacteristicTileComponent::Allocation.new(
      url: new_character_path(party), fields: safe_join([ hidden_field_tag(:step, 3, id: nil), carried_fields(except_points: key) ]),
      points: points, can_add: remaining_points.positive?, can_remove: points.positive?
    )
  end
end
