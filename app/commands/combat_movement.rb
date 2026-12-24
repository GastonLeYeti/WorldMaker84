# Movement of a player's pawn during the active combat of its party: during the
# turn of his character, to a cell he reaches with the cells left; during the
# placement phase, to a cell around the start cell, no movement being counted
# (CombatTactics#moves). The cost is the length of the way walked, counted by
# the server on the participant. The game master has no limit, and outside a
# combat nothing applies.
#
# Every impossible move gets one and the same refusal, whatever the reason
# (wall, occupied, too far, hidden creature): it betrays nothing.
class CombatMovement
  # Refusal of a move, with a French message.
  class Refused < StandardError; end

  # The rule applying to +pawn+ moved by a player, nil when none applies
  # (game master, no active combat).
  def self.for(party, pawn, game_master:)
    return nil if game_master

    combat = Combat.active_for(party)
    combat && new(combat, pawn)
  end

  # A pawn moved outside the rule above: only the game master moves one during
  # a combat, and a placement phase follows him (new start cell).
  def self.moved_by_game_master(party, pawn)
    combat = Combat.active_for(party)
    CombatEncounter.new(combat).moved_by_game_master(pawn) if combat&.placement?
  rescue CombatEncounter::Refused
    nil # the combat ended meanwhile
  end

  def initialize(combat, pawn)
    @combat = combat
    @pawn = pawn
  end

  # Runs the move given by the block (true when the pawn was saved) under the
  # lock of the combat, on the cell the pawn stands on by then; refuses it
  # beforehand when the character may not move now or not to +cell+.
  def move_to(cell)
    Combat.transaction do
      participant = locked_participant
      @pawn.reload
      cost = tactics(participant).moves[cell]
      refuse_move! unless cost && yield
      participant.update!(movement_used: participant.movement_used + cost) unless @combat.placement?
      @participant = participant
    end
    true
  rescue ActiveRecord::RecordNotUnique
    refuse_move!
  end

  # Cells used and allowed for the turn, after the move.
  def movement = @participant && GmProjection.movement(@participant)

  private

  # The participant of the pawn, when it may move now.
  def locked_participant
    @combat.lock!
    participant = @combat.participants.lock.find_by(character_id: @pawn.character_id) if @combat.active?
    return participant if participant && (@combat.placement? || @combat.current_participant_id == participant.id)

    raise Refused, I18n.t("token_positions.errors.not_your_turn")
  end

  def tactics(participant)
    CombatTactics.new(participant, CombatViewpoint.new(@pawn.map_state, pawn: @pawn))
  end

  def refuse_move! = raise(Refused, I18n.t("token_positions.errors.cell_not_visible"))
end
