# An arsenal item needs a kind or a range type: the consistency CHECK of
# armories also refuses a row with neither (it used to let it through).
class RequireKindOrRangeTypeOnArmories < ActiveRecord::Migration[8.1]
  KIND_RANGE_TYPE_RULE = <<~SQL.squish.freeze
    kind IS NULL OR kind = 'power'
    OR (kind = 'melee' AND range_type IS NULL)
    OR (kind = 'explosive' AND range_type = 'area')
    OR (kind IN ('ranged', 'thrown') AND range_type IS NOT NULL)
  SQL

  def up
    replace_rule("(#{KIND_RANGE_TYPE_RULE}) AND NOT (kind IS NULL AND range_type IS NULL)")
  end

  def down
    replace_rule(KIND_RANGE_TYPE_RULE)
  end

  private

  def replace_rule(expression)
    remove_check_constraint :armories, name: "armories_kind_range_type_consistent"
    add_check_constraint :armories, expression, name: "armories_kind_range_type_consistent"
  end
end
