# Lookbook catalogue of the failed party deletion control (/lookbook in
# development). The record is built in memory, never saved.
class PartyDeletionPreview < ViewComponent::Preview
  # @label Supprimer la partie (bouton danger et popup de confirmation)
  def deletion_control
    render PartyDeletionComponent.new(party: Party.instantiate("id" => 1, "name" => "Les Brumes d'Ys", "status" => "failed"))
  end
end
