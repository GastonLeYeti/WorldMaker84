# Lookbook catalogue of the party card of the dashboard (/lookbook in
# development). Records are built in memory, never saved.
class PartyCardPreview < ViewComponent::Preview
  # @label Partie menée, prête
  def led_ready
    render PartyCardComponent.new(party: sample_party("Les Cendres de Valmorne", "ready"), role: :gm, meta: "5 joueurs")
  end

  # @label Partie menée, en génération
  def led_generating
    render PartyCardComponent.new(party: sample_party("Sous les Racines d'Ombrelieu", "generating"), role: :gm, meta: "4 joueurs")
  end

  # @label Partie menée, échec de la génération
  def led_failed
    render PartyCardComponent.new(party: sample_party("Le Pacte du Sel", "failed"), role: :gm, meta: "Aucun joueur")
  end

  # @label Partie jouée
  def played
    render PartyCardComponent.new(party: sample_party("La Marche des Neuf Portes", "ready"), role: :player,
                                  meta: "MJ Ambre, #AME-5678")
  end

  private

  def sample_party(name, status)
    Party.instantiate("id" => 1, "name" => name, "status" => status)
  end
end
