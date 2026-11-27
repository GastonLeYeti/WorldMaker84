class CreatePartiesAndPartyMemberships < ActiveRecord::Migration[8.1]
  def change
    create_table :parties do |t|
      t.string :name, null: false
      t.timestamps
    end

    create_table :party_memberships do |t|
      t.references :user, null: false, foreign_key: { on_delete: :restrict }
      t.references :party, null: false, foreign_key: { on_delete: :restrict }
      # 0 = gm, 1 = player (see PartyMembership.roles)
      t.integer :role, null: false
      t.timestamps
    end

    add_index :party_memberships, [ :party_id, :user_id ], unique: true
    add_index :party_memberships, :party_id, unique: true, where: "role = 0",
              name: "index_party_memberships_one_gm_per_party"
    add_check_constraint :party_memberships, "role IN (0, 1)", name: "party_memberships_role_known"
  end
end
