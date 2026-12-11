# Lookbook catalogue of the party creation components (/lookbook in
# development). Nothing is read from the database.
class PartyCreationPreview < ViewComponent::Preview
  # @label Stepper de création de partie, étape Joueurs
  def stepper
    render CreationStepperComponent.new(current: 2, links: { 1 => "#", 2 => "#" }, flow: :party)
  end
end
