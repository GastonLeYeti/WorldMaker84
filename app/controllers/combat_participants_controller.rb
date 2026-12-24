# Participants of the active combat. The game master adds one (initiative
# rolled by the server, inserted in the order) or removes one; the action
# economy is checked by the game master for anybody and by a player for the
# participant of his own character only. A participant is looked up through
# the policy scope AND inside the active combat of the party of the URL (404
# otherwise); only the three flags are read from the request.
class CombatParticipantsController < ApplicationController
  include PartyScoped
  include CombatScoped

  # POST /parties/:party_id/combat/participants  { character_id } or { creature_token_id }
  def create
    combat = active_combat
    authorize CombatParticipant.new(combat: combat), :create?
    CombatEncounter.new(combat).add(requested_fighter)
    answer_with_combat(:created)
  end

  # PATCH /parties/:party_id/combat/participants/:id  { action_used, bonus_action_used, reaction_used }
  def update
    participant = find_participant
    authorize participant
    flags = CombatParticipant::ACTION_COLUMNS.filter_map { |column| [ column, boolean(params[column]) ] if params.key?(column) }.to_h
    return render_errors(I18n.t("combats.errors.invalid_actions")) if flags.empty? || flags.value?(:invalid)

    # Nobody acts before the first turn.
    return render_errors(I18n.t("combats.errors.placement_open")) if participant.combat.placement?

    participant.update!(flags)
    CombatBroadcast.game_master_only(party)
    render json: { actions: GmProjection.actions(participant) }
  end

  # DELETE /parties/:party_id/combat/participants/:id
  def destroy
    participant = find_participant
    authorize participant
    CombatEncounter.new(participant.combat).remove(participant)
    # Out of a placement phase, a character sees from its own cell again.
    PartyVision.recompute_party(party.id) if participant.start_cell && participant.combat.placement?
    answer_with_combat
  end

  private

  def find_participant
    policy_scope(CombatParticipant).where(combat_id: active_combat.id).find(params[:id])
  end

  def requested_fighter
    return character_fighter(params[:character_id]) if params[:character_id].present?
    return creature_fighter(params[:creature_token_id]) if params[:creature_token_id].present?

    raise CombatEncounter::Refused, I18n.t("combats.errors.no_participant")
  end
end
