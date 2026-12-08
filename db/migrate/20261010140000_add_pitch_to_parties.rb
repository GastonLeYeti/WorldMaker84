class AddPitchToParties < ActiveRecord::Migration[8.1]
  def change
    # Free text of the game master, input of the generation; empty or NULL accepted.
    # The bound mirrors Party::PITCH_MAX_LENGTH (a wide technical limit, not a functional one).
    add_column :parties, :pitch, :text
    add_check_constraint :parties, "char_length(pitch) <= 20000", name: "parties_pitch_max_length"
  end
end
