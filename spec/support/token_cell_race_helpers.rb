# Helpers for the acceptance specs of Trello qqNlRdYo "Intégrité des pions :
# une seule pièce par case (index unique) et coordonnées mal formées en 422".
#
# Contract asked of the developer (fixed by the acceptance specs):
# - a unique index on token_positions (map_state_id, x, y), without condition,
#   so that a second pawn on a taken cell of the same map raises
#   ActiveRecord::RecordNotUnique, whatever the validations say;
# - the move (`PATCH /parties/:party_id/token_positions/:id`) answers 422 JSON
#   `{ "errors" => [String, ...] }` when the database refuses the cell, and
#   for any coordinate that is not a plain decimal integer: "08", "1.5", 1.5,
#   "abc", "", null, an array or an object. A refused move changes and
#   broadcasts nothing;
# - TokenPosition.place_initial! and TokenPosition.place_missing! raise
#   ActiveRecord::RecordInvalid (a validation error) when the database refuses
#   the cell; the calling transaction is rolled back, so no pawn of the batch
#   is kept. Over HTTP the sheet creation and the map save answer 422 (never
#   500, never the 409 "map already exists").
#
# The race is simulated without threads: right after the validation of the
# pawn being written succeeds (TokenPosition#valid?), a rival writer inserts a
# pawn of a sheet of another party on the very same cell, bypassing the
# validations (insert!). The pawn being written then reaches the database on
# a cell that its own validation saw free: only the unique index can refuse
# it. The rival runs inside the transaction of the request, so it is rolled
# back with it; the specs check the refusal, the absence of the losing pawn
# and the absence of any duplicate (map_state_id, x, y).
module TokenCellRaceHelpers
  # Arms the rival writer. It fires once, for the first TokenPosition whose
  # validation succeeds and for which +selector+ returns true. Returns a hash
  # whose :fired key tells whether the rival wrote.
  def rival_takes_cell_after_validation(&selector)
    rival_sheet = create(:character)
    state = { fired: false }
    allow_any_instance_of(TokenPosition).to receive(:valid?).and_wrap_original do |original, *args|
      record = original.receiver
      valid = original.call(*args)
      if valid && !state[:fired] && selector.call(record)
        state[:fired] = true
        insert_rival_pawn(rival_sheet, record)
      end
      valid
    end
    state
  end

  # Every (map_state_id, x, y) held by more than one pawn.
  def duplicate_cells = TokenPosition.group(:map_state_id, :x, :y).having("COUNT(*) > 1").count

  private

  def insert_rival_pawn(rival_sheet, record)
    TokenPosition.insert!({ map_state_id: record.map_state_id, character_id: rival_sheet.id,
                            x: record.x, y: record.y })
  end
end

RSpec.configure { |config| config.include TokenCellRaceHelpers, token_cell_race: true }
