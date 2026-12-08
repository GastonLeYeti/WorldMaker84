# Lookbook catalogue of the party shell rail (/lookbook in development).
class TabRailPreview < ViewComponent::Preview
  # @label Rail du MJ, hors mode combat
  def game_master
    render TabRailComponent.new(role: :gm, active: :map, delivered_only: false)
  end

  # @label Rail du MJ, en mode combat
  def game_master_in_combat
    render TabRailComponent.new(role: :gm, active: :combat, combat_mode: true, delivered_only: false)
  end

  # @label Rail du joueur
  def player
    render TabRailComponent.new(role: :player, active: :my_sheet, delivered_only: false)
  end
end
