class CreateCharacters < ActiveRecord::Migration[8.1]
  POINT_COLUMNS = %i[strength_points dexterity_points constitution_points
                     intelligence_points wisdom_points charisma_points].freeze

  def change
    # Character sheet of a player in a party: race, job, the 6 points spread
    # over the characteristics and the bonus skill. Own skills of the race and
    # of the job are read on them, never copied here.
    create_table :characters do |t|
      t.references :party, null: false, foreign_key: { on_delete: :restrict }
      t.references :user, null: false, foreign_key: { on_delete: :restrict }
      t.references :race, null: false, foreign_key: { on_delete: :restrict }
      t.references :job, null: false, foreign_key: { on_delete: :restrict }
      t.references :bonus_skill, null: false, foreign_key: { to_table: :skills, on_delete: :restrict }
      POINT_COLUMNS.each { |column| t.integer column, null: false, default: 0 }
      t.timestamps
    end

    add_index :characters, [ :party_id, :user_id ], unique: true
    POINT_COLUMNS.each do |column|
      add_check_constraint :characters, "#{column} >= 0", name: "characters_#{column}_not_negative"
    end
    add_check_constraint :characters, POINT_COLUMNS.join(" + ") + " = 6", name: "characters_points_total_six"
  end
end
