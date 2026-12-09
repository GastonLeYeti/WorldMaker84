# Lookbook catalogue of the party creation components (/lookbook in
# development). Nothing is read from the database.
class PartyCreationPreview < ViewComponent::Preview
  # @label Choix d'un univers du MJ, non sélectionné
  def own_universe
    render UniverseChoiceComponent.new(value: 1, name: "Valmorne", monogram: "VA", selected: false, detail: "7 races · 9 métiers · 12 armes")
  end

  # @label Choix d'un univers officiel, sélectionné
  def official_universe_selected
    render UniverseChoiceComponent.new(value: 2, name: "Far-West", monogram: "FW", selected: true, compact: true, detail: "6 races")
  end

  # @label Stepper de création de partie, étape Joueurs
  def stepper
    render CreationStepperComponent.new(current: 2, links: { 1 => "#", 2 => "#" }, flow: :party)
  end
end
