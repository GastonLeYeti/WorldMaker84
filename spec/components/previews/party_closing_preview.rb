# Lookbook catalogue of the party closing control and of the Archives history
# (/lookbook in development). Records are built in memory, never saved.
class PartyClosingPreview < ViewComponent::Preview
  # @label Fermer la partie (bouton danger et popup de confirmation)
  def closing_control
    render PartyClosingComponent.new(party: sample_party("Les Brumes d'Ys", 1))
  end

  # @label Archives : parties fermées
  def archives
    parties = [ sample_party("Les Brumes d'Ys", 1, closed_at: Time.utc(2026, 9, 1)),
                sample_party("Le Dernier Phare", 2, closed_at: Time.utc(2026, 8, 12)) ]
    render ArchivesComponent.new(parties: parties, roles: { 1 => "gm", 2 => "player" })
  end

  # @label Archives : aucune partie
  def archives_empty
    render ArchivesComponent.new(parties: [], roles: {})
  end

  private

  def sample_party(name, id, closed_at: nil)
    Party.instantiate("id" => id, "name" => name, "status" => "ready", "closed_at" => closed_at)
  end
end
