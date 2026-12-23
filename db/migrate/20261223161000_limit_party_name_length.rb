# Bounds the name of a party (Party::NAME_MAX_LENGTH). Longer existing names are
# truncated first; rolling back removes the bound but does not restore them.
class LimitPartyNameLength < ActiveRecord::Migration[8.1]
  def up
    execute "UPDATE parties SET name = left(name, 80) WHERE char_length(name) > 80"
    add_check_constraint :parties, "char_length(name) <= 80", name: "parties_name_max_length"
  end

  def down
    remove_check_constraint :parties, name: "parties_name_max_length"
  end
end
