# Combat of the party of the URL for the combat controllers: the active combat
# (404 without one), the fighters looked up inside the party only (a sheet of
# the party, an instance of its map: 404 otherwise), the refusals answered as
# 422 and every accepted change broadcast.
module CombatScoped
  extend ActiveSupport::Concern
  include CombatResponses

  included do
    rescue_from CombatEncounter::Refused, with: :render_refusal
  end

  private

  def active_combat = Combat.active.where(party_id: party.id).first!

  # A sheet of the party with its pawn on the map.
  def character_fighter(id)
    character = party_scoped(Character).find(id)
    raise CombatEncounter::Refused, I18n.t("combats.errors.not_on_map", name: character.name) if character.token_position.nil?

    character
  end

  def creature_fighter(id) = CreatureToken.where(map_state_id: party_scoped(MapState).select(:id)).find(id)

  def render_refusal(error) = render_errors(error.message)

  # The combat after a change, to the three audiences; the answer is the
  # projection of the game master.
  def answer_with_combat(status = :ok)
    CombatBroadcast.combat(party)
    render json: { combat: GmProjection.combat(Combat.active_for(party)) }, status: status
  end
end
