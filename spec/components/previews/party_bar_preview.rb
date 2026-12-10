# Lookbook catalogue of the party bar (/lookbook in development).
class PartyBarPreview < ViewComponent::Preview
  # @label Barre de partie du MJ
  def game_master
    render PartyBarComponent.new(party: demo_party, role: :gm, active: :map)
  end

  # @label Barre de partie du joueur
  def player
    render PartyBarComponent.new(party: demo_party, role: :player, active: :my_sheet)
  end

  private

  def demo_party
    Party.new(id: 0, name: "Les Cendres de Valmorne", status: "ready")
  end
end
