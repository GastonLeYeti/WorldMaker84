class CreateArmories < ActiveRecord::Migration[8.1]
  def change
    # Armory: item of the arsenal of a universe. Two independent restrictions
    # (races, jobs); each is either "all" (flag true, no list) or a list kept
    # in a join table. Join rows block the deletion of a listed race or job.
    create_table :armories do |t|
      t.references :universe, null: false, foreign_key: { on_delete: :restrict }
      # Universe the item was imported from (future multiverse composition).
      t.references :source_universe, foreign_key: { to_table: :universes, on_delete: :restrict }
      t.string :name, null: false
      t.string :range_type, null: false
      t.boolean :all_races, null: false, default: true
      t.boolean :all_jobs, null: false, default: true
      t.timestamps
    end

    add_check_constraint :armories, "btrim(name) <> ''", name: "armories_name_not_blank"
    add_check_constraint :armories, "range_type IN ('targeted', 'area')", name: "armories_range_type_known"

    create_join_table_for :race
    create_join_table_for :job
  end

  private

  def create_join_table_for(kind)
    table = :"armory_#{kind.to_s.pluralize}"
    create_table table do |t|
      t.references :armory, null: false, foreign_key: { on_delete: :cascade }
      t.references kind, null: false, foreign_key: { on_delete: :restrict }
      t.timestamps
    end
    add_index table, [ :armory_id, :"#{kind}_id" ], unique: true
  end
end
