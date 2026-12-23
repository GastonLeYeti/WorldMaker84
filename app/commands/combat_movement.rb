# Movement of a player's pawn during the active combat of its party: allowed
# only during the turn of the character, within Rules::Movement::CELLS_PER_TURN
# cells per turn (grid distance, diagonal = 1). The cells moved are counted
# by the server on the participant. The game master has no limit, and outside
# a combat nothing applies.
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

  def initialize(combat, pawn)
    @combat = combat
    @pawn = pawn
  end

  # Runs the move given by the block (true when the pawn was saved) under the
  # lock of the participant; refuses it beforehand when it is not the turn of
  # the character or when it goes beyond the cells left. Returns the block's result.
  def move_to(cell)
    CombatParticipant.transaction do
      participant = @combat.participants.lock.find_by(character_id: @pawn.character_id)
      raise Refused, I18n.t("token_positions.errors.not_your_turn") unless participant && current?(participant)

      distance = Rules::Movement.distance([ @pawn.x, @pawn.y ], cell)
      check_budget!(participant, distance)
      moved = yield
      participant.update!(movement_used: participant.movement_used + distance) if moved
      @participant = participant
      moved
    end
  end

  # Cells used and allowed for the turn, after the move.
  def movement = @participant && GmProjection.movement(@participant)

  private

  def current?(participant) = @combat.reload.current_participant_id == participant.id

  def check_budget!(participant, distance)
    return if participant.movement_used + distance <= Rules::Movement::CELLS_PER_TURN

    raise Refused, I18n.t("token_positions.errors.movement_exceeded", max: Rules::Movement::CELLS_PER_TURN,
                                                                     used: participant.movement_used)
  end
end
