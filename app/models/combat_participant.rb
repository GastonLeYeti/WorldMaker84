# One fighter of a combat: a character (kind "player") or a creature instance
# (kind "hostile"), exactly one of the two. It keeps its initiative total and
# its Dexterity score (the tie-break), its place in the order, the action
# economy of its turn and the cells moved during its turn. A character of a
# placement phase also has a start cell, the centre of its player's choices.
class CombatParticipant < ApplicationRecord
  ACTION_COLUMNS = %i[action_used bonus_action_used reaction_used].freeze

  belongs_to :combat
  belongs_to :character, optional: true
  belongs_to :creature_token, optional: true

  validate :exactly_one_fighter

  def kind = character_id ? "player" : "hostile"

  def name = character ? character.name : creature_token.name

  # Cell of the fighter on the map: its pawn or the creature instance.
  def cell
    fighter = character ? character.token_position : creature_token
    fighter && [ fighter.x, fighter.y ]
  end

  def start_cell = start_x && [ start_x, start_y ]

  # Cells the fighter may still move during its turn, never negative.
  def movement_left = [ Rules::Movement::CELLS_PER_TURN - movement_used, 0 ].max

  def current_hit_points = character ? character.current_hit_points : creature_token.current_hit_points_bounded

  def max_hit_points = character ? character.max_hit_points : creature_token.max_hit_points

  # Key of the initiative order: participants sharing it are tied.
  def order_key = [ initiative, dexterity ]

  # Clears the action economy and the movement: the start of its turn.
  def start_turn!
    update!(action_used: false, bonus_action_used: false, reaction_used: false, movement_used: 0)
  end

  private

  def exactly_one_fighter
    errors.add(:base, :invalid) unless [ character_id, creature_token_id ].compact.size == 1
  end
end
