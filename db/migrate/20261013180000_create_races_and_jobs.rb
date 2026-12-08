class CreateRacesAndJobs < ActiveRecord::Migration[8.1]
  MODIFIERS = %i[strength_modifier dexterity_modifier constitution_modifier
                 intelligence_modifier wisdom_modifier charisma_modifier].freeze

  def change
    # Race and Job share one mechanical schema: a name, one signed modifier
    # per fixed characteristic and a free-text own skill, distinct from the
    # global skill pool. Names are deliberately not unique.
    %i[races jobs].each do |table|
      create_table table do |t|
        t.references :universe, null: false, foreign_key: { on_delete: :restrict }
        # Universe the record was imported from (future multiverse composition).
        t.references :source_universe, foreign_key: { to_table: :universes, on_delete: :restrict }
        t.string :name, null: false
        t.text :own_skill, null: false
        MODIFIERS.each { |column| t.integer column, null: false, default: 0 }
        t.timestamps
      end

      add_check_constraint table, "btrim(name) <> ''", name: "#{table}_name_not_blank"
      add_check_constraint table, "btrim(own_skill) <> ''", name: "#{table}_own_skill_not_blank"
    end
  end
end
