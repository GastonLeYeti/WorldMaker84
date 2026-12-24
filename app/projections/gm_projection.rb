# Game master view of party data. Explicit allow-list, never a bulk
# serialization of the model.
class GmProjection
  MAP_KEYS = %i[width height cells start_points].freeze

  # Full map: grid, cell kinds and start point.
  def self.map_state(map)
    MAP_KEYS.index_with { |key| map.public_send(key) }
  end

  # Every pawn of the map, published or not: id, cell and label (name of the
  # character). Raw positions, no fog.
  def self.tokens(map)
    map.token_positions.includes(:character).order(:id).map do |pawn|
      { id: pawn.id, x: pawn.x, y: pawn.y, label: pawn.character.name }
    end
  end

  # Every creature instance of the map, hidden or not: id, cell, label (name
  # and number) and hit points.
  def self.creature_tokens(map)
    map.creature_tokens.includes(:creature).order(:id).map do |token|
      { id: token.id, x: token.x, y: token.y, label: token.name,
        hit_points: hit_points(token.current_hit_points_bounded, token.max_hit_points) }
    end
  end

  # The whole combat for the game master: every participant in order with its
  # fighter (character_id or creature_token_id, for the damage and healing
  # requests), initiative, tie, hit points, state, action economy and movement. Nil
  # without combat.
  def self.combat(combat)
    return nil if combat.nil?

    participants = combat.participants.includes(character: %i[race job], creature_token: :creature).to_a
    { round: combat.round, phase: combat.phase,
      participants: participants.map { |participant| combat_participant(participant, combat, participants) } }
  end

  def self.combat_participant(participant, combat, participants)
    {
      id: participant.id, name: participant.name, kind: participant.kind, initiative: participant.initiative,
      character_id: participant.character_id, creature_token_id: participant.creature_token_id,
      current: participant.id == combat.current_participant_id,
      tied_with: participants.filter_map { |other| other.id if other.id != participant.id && other.order_key == participant.order_key },
      hit_points: hit_points(participant.current_hit_points, participant.max_hit_points),
      actions: actions(participant), movement: movement(participant)
    }
  end
  private_class_method :combat_participant

  # Current and maximum hit points with the state computed by the server.
  def self.hit_points(current, max)
    { current: current, max: max, state: Rules::HitPoints.state(current: current, max: max) }
  end

  def self.actions(participant)
    { action: participant.action_used, bonus_action: participant.bonus_action_used, reaction: participant.reaction_used }
  end

  # Cells used, cells per turn and cells left this turn, computed here so that
  # the interface displays them as is (never negative).
  def self.movement(participant)
    max = Rules::Movement::CELLS_PER_TURN
    { used: participant.movement_used, max: max, remaining: participant.movement_left }
  end

  # Breakdown of the vision radius of every character of the party, by id:
  # base, skill bonus, item bonus, manual adjustment and final radius. Game
  # master only: the adjustment never reaches the table nor the TV.
  def self.vision(party)
    party.characters.includes(:race, :job, :bonus_skill).order(:id).map { |character| vision_entry(character) }
  end

  # Breakdown of the vision radius of one character (see .vision).
  def self.vision_entry(character)
    result = Rules::VisionRadius.call(character: character)
    { id: character.id, name: character.name, base: result.base, skill: result.skill_bonus,
      items: result.item_bonus, adjustment: result.adjustment, total: result.radius }
  end

  # Pitch data of the game master: his draft, the published version and its
  # date (nil when never published), and the publication state:
  # "never_published", "up_to_date" (the published version equals the draft)
  # or "draft_differs".
  def self.pitch(party)
    {
      draft: party.pitch,
      published_text: party.published_pitch,
      published_at: party.pitch_published_at&.utc&.iso8601,
      state: pitch_state(party)
    }
  end

  def self.pitch_state(party)
    return "never_published" unless party.pitch_published?

    party.published_pitch == party.pitch.to_s ? "up_to_date" : "draft_differs"
  end
  private_class_method :pitch_state
end
