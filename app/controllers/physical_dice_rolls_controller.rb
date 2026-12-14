# Entry of a physical roll by a member of the table: same rules, history and
# broadcast as a virtual roll (DiceRollsController), but the values come from
# real dice and are validated against the range of each die.
class PhysicalDiceRollsController < DiceRollsController
  # POST /parties/:party_id/physical_dice_rolls  { dice: [{ sides, value }], modifier }
  private

  def record(command) = command.physical(roll_attributes)

  def roll_attributes = params.permit(:modifier, dice: %i[sides value]).to_h
end
