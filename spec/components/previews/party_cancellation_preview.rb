# Lookbook catalogue of the party cancellation control (/lookbook in
# development). The record is built in memory, never saved.
class PartyCancellationPreview < ViewComponent::Preview
  # @label Annuler la partie (bouton danger et popup de confirmation)
  def cancellation_control
    render PartyCancellationComponent.new(party: Party.instantiate("id" => 1, "name" => "Les Brumes d'Ys", "status" => "generating"))
  end
end
