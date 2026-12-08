# Character name shown on the pawn. Existing sheets fall back to the pseudo of
# their account, cut to 30 characters (Character::NAME_MAX_LENGTH).
class AddNameToCharacters < ActiveRecord::Migration[8.0]
  def up
    add_column :characters, :name, :string
    execute <<~SQL.squish
      UPDATE characters SET name = LEFT(users.pseudo, 30)
      FROM users WHERE users.id = characters.user_id
    SQL
    change_column_null :characters, :name, false
    add_check_constraint :characters, "char_length(name) BETWEEN 1 AND 30", name: "characters_name_length"
  end

  def down
    remove_column :characters, :name
  end
end
