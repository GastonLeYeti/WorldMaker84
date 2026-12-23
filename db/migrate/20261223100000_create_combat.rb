# Combat on the map: creature instances placed by the game master, current hit
# points of the sheets, and the encounter (one active combat per party, its
# participants in initiative order with their action economy and movement).
class CreateCombat < ActiveRecord::Migration[8.1]
  def change
    # Current hit points of a sheet; NULL until the first change, read as the
    # maximum (computed on read from the race, the job and the points).
    add_column :characters, :current_hit_points, :integer
    add_check_constraint :characters, "current_hit_points >= 0", name: "characters_current_hit_points_not_negative"

    create_table :creature_tokens do |t|
      t.references :map_state, null: false, foreign_key: true
      t.references :creature, null: false, foreign_key: true
      t.integer :x, null: false
      t.integer :y, null: false
      t.integer :number, null: false
      t.integer :current_hit_points, null: false
      t.timestamps
      t.index %i[map_state_id x y], unique: true
      t.index %i[map_state_id creature_id number], unique: true, name: "index_creature_tokens_on_map_creature_number"
      t.check_constraint "x >= 0 AND y >= 0", name: "creature_tokens_coordinates_not_negative"
      t.check_constraint "number >= 1", name: "creature_tokens_number_positive"
      t.check_constraint "current_hit_points >= 0", name: "creature_tokens_current_hit_points_not_negative"
    end

    create_table :combats do |t|
      t.references :party, null: false, foreign_key: true
      t.integer :round, null: false, default: 1
      t.bigint :current_participant_id
      t.datetime :ended_at
      t.timestamps
      t.index :party_id, unique: true, where: "ended_at IS NULL", name: "index_combats_one_active_per_party"
      t.check_constraint "round >= 1", name: "combats_round_positive"
    end

    create_table :combat_participants do |t|
      t.references :combat, null: false, foreign_key: true
      t.references :character, foreign_key: true
      t.references :creature_token, foreign_key: true
      t.integer :position, null: false
      t.integer :initiative, null: false
      t.integer :dexterity, null: false
      t.boolean :action_used, null: false, default: false
      t.boolean :bonus_action_used, null: false, default: false
      t.boolean :reaction_used, null: false, default: false
      t.integer :movement_used, null: false, default: 0
      t.timestamps
      t.index %i[combat_id character_id], unique: true, where: "character_id IS NOT NULL"
      t.index %i[combat_id creature_token_id], unique: true, where: "creature_token_id IS NOT NULL"
      t.check_constraint "num_nonnulls(character_id, creature_token_id) = 1", name: "combat_participants_one_fighter"
      t.check_constraint "movement_used >= 0", name: "combat_participants_movement_not_negative"
    end

    add_foreign_key :combats, :combat_participants, column: :current_participant_id, on_delete: :nullify
  end
end
