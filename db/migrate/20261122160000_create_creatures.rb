# Creature: bestiary entry of a universe (never of a party). Characteristics
# are integers 1..30, hit points 1..999, behavior at most 280 characters and
# rarity one of the shared English keys; the database repeats these rules.
class CreateCreatures < ActiveRecord::Migration[8.1]
  ABILITIES = %w[strength dexterity constitution intelligence wisdom charisma].freeze
  RARITIES = %w[common uncommon rare epic legendary].freeze

  def change
    create_table :creatures do |t|
      t.references :universe, null: false, foreign_key: { on_delete: :restrict }
      # Universe the entry was imported from (future multiverse composition).
      t.references :source_universe, foreign_key: { to_table: :universes, on_delete: :restrict }
      t.string :name, null: false
      t.text :description
      ABILITIES.each { |ability| t.integer ability, null: false }
      t.integer :hit_points, null: false
      t.string :behavior, limit: 280
      t.string :rarity, null: false
      t.timestamps
    end

    add_index :creatures, [ :universe_id, :name ], unique: true
    add_check_constraint :creatures, "btrim(name) <> ''", name: "creatures_name_not_blank"
    ABILITIES.each do |ability|
      add_check_constraint :creatures, "#{ability} BETWEEN 1 AND 30", name: "creatures_#{ability}_range"
    end
    add_check_constraint :creatures, "hit_points BETWEEN 1 AND 999", name: "creatures_hit_points_range"
    add_check_constraint :creatures, "rarity IN (#{RARITIES.map { |key| "'#{key}'" }.join(', ')})",
                         name: "creatures_rarity_known"
  end
end
