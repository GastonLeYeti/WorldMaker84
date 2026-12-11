# Lookbook catalogue of the pitch publication block of the game master's tab
# (/lookbook in development). Records are built in memory, never saved.
class PitchPublicationPreview < ViewComponent::Preview
  # @label Jamais publié (bouton Publier)
  def never_published
    render_state("never_published", nil)
  end

  # @label Publié, à jour (aucun bouton)
  def up_to_date
    render_state("up_to_date", "2026-12-06T14:30:00Z")
  end

  # @label Publié, brouillon modifié (bouton Republier)
  def draft_differs
    render_state("draft_differs", "2026-12-06T14:30:00Z")
  end

  private

  def render_state(state, published_at)
    party = Party.instantiate("id" => 1, "name" => "Les Brumes d'Ys", "status" => "ready")
    render PitchPublicationComponent.new(party: party, pitch: { state: state, published_at: published_at })
  end
end
