# Lookbook catalogue of the sheet creation components (/lookbook in
# development). Records are built in memory, never saved.
class CharacterCreationPreview < ViewComponent::Preview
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

  private

  def sample_race(source: nil)
    Race.new(name: "Ombrin", own_skill: "Vision des ombres", dexterity_modifier: 3, strength_modifier: -1, source_universe: source)
  end
end
