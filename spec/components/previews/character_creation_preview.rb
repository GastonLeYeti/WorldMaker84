# Lookbook catalogue of the sheet creation components (/lookbook in
# development). Records are built in memory, never saved.
class CharacterCreationPreview < ViewComponent::Preview
  # @label Choix de race, non sélectionné
  def race_choice
    render TemplateChoiceComponent.new(field: "race_id", record: sample_race, selected: false, skill_label: t("character_creation.skill_labels.race"))
  end

  # @label Choix de race, sélectionné, avec badge d'origine
  def race_choice_selected_with_origin
    render TemplateChoiceComponent.new(field: "race_id", record: sample_race(source: Universe.new(name: "Brumeval")), selected: true,
                                       skill_label: t("character_creation.skill_labels.race"))
  end

  # @label Stepper, étape Métier
  def stepper
    render CreationStepperComponent.new(current: 2, links: { 1 => "#", 2 => "#" })
  end

  # @label Aperçu de la fiche
  def sheet_preview
    race = sample_race
    job = Job.new(name: "Éclaireur", own_skill: "Pistage", charisma_modifier: -1)
    render SheetPreviewComponent.new(sheet: Rules::CharacterSheet.call(race: race, job: job), race: race, job: job)
  end

  # @label Aperçu de la fiche, rien de choisi
  def sheet_preview_empty
    render SheetPreviewComponent.new(sheet: Rules::CharacterSheet.call(race: Race.new, job: Job.new), race: nil, job: nil)
  end

  # @label Tuile de caractéristique avec contrôles + / − (étape 3)
  def characteristic_tile_allocation
    sheet = Rules::CharacterSheet.call(race: sample_race, job: Job.new, points: { dexterity: 2 })
    allocation = CharacteristicTileComponent::Allocation.new(url: "#", fields: "".html_safe, points: 2, can_add: true, can_remove: true)
    render CharacteristicTileComponent.new(key: :dexterity, values: sheet.characteristics[:dexterity], allocation: allocation)
  end

  # @label Choix de compétence bonus, libre
  def skill_choice
    render SkillChoiceComponent.new(skill: Skill.new(name: "Discrétion"), selected: false)
  end

  # @label Choix de compétence bonus, sélectionné
  def skill_choice_selected
    render SkillChoiceComponent.new(skill: Skill.new(name: "Discrétion"), selected: true)
  end

  # @label Choix de compétence bonus, déjà acquise (raciale)
  def skill_choice_acquired
    render SkillChoiceComponent.new(skill: Skill.new(name: "Perception"), selected: false, acquired: :racial)
  end

  private

  def sample_race(source: nil)
    Race.new(name: "Ombrin", own_skill: "Vision des ombres", dexterity_modifier: 3, strength_modifier: -1, source_universe: source)
  end
end
