class CreateSkills < ActiveRecord::Migration[8.1]
  def change
    # Global pool of skills shared by every universe: deliberately no reference
    # to a universe. Seeded by the platform and frozen in V1.
    create_table :skills do |t|
      t.string :name, null: false
      t.text :description
      t.timestamps
    end

    # Names are unique regardless of case, enforced by the database too.
    add_index :skills, "lower(name)", unique: true, name: "index_skills_on_lower_name"
    add_check_constraint :skills, "btrim(name) <> ''", name: "skills_name_not_blank"
  end
end
