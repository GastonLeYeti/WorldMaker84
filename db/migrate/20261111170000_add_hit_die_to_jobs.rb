# Hit die of a job (option B): the max hit points of a sheet are the maximum
# of the die plus 2 x the Constitution modifier. Existing jobs are backfilled
# with "d8" (the middle die, the same value the factory uses); the default is
# then dropped so a new job must choose its die explicitly (NOT NULL, no default).
class AddHitDieToJobs < ActiveRecord::Migration[8.1]
  def up
    add_column :jobs, :hit_die, :string, null: false, default: "d8"
    change_column_default :jobs, :hit_die, from: "d8", to: nil
    add_check_constraint :jobs, "hit_die IN ('d6', 'd8', 'd10', 'd12')", name: "jobs_hit_die_allowed"
  end

  def down
    remove_check_constraint :jobs, name: "jobs_hit_die_allowed"
    remove_column :jobs, :hit_die
  end
end
