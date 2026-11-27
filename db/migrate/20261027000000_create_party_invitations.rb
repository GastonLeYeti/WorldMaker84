# Invitations to a party: nominative (targets an account) or by shareable code.
# Integers back the enums (kind: 0 nominative, 1 code; state: 0 pending,
# 1 accepted, 2 declined, 3 revoked). The database itself enforces the
# kind/account coherence and the uniqueness rules.
class CreatePartyInvitations < ActiveRecord::Migration[8.1]
  def change
    create_table :party_invitations do |t|
      t.references :party, null: false, foreign_key: { on_delete: :restrict }
      t.references :creator, null: false, foreign_key: { to_table: :users, on_delete: :restrict }
      t.references :invited_user, foreign_key: { to_table: :users, on_delete: :restrict }
      t.integer :kind, null: false
      t.integer :state, null: false, default: 0
      t.string :code
      t.timestamps
    end

    add_check_constraint :party_invitations, "kind IN (0, 1)", name: "party_invitations_kind_known"
    add_check_constraint :party_invitations, "state IN (0, 1, 2, 3)", name: "party_invitations_state_known"
    add_check_constraint :party_invitations,
                         "(kind = 0 AND invited_user_id IS NOT NULL AND code IS NULL) OR " \
                         "(kind = 1 AND invited_user_id IS NULL AND code IS NOT NULL)",
                         name: "party_invitations_kind_matches_columns"

    add_index :party_invitations, :code, unique: true
    add_index :party_invitations, %i[party_id invited_user_id], unique: true,
              where: "kind = 0 AND state = 0", name: "index_party_invitations_one_pending_nominative"
    add_index :party_invitations, :party_id, unique: true,
              where: "kind = 1 AND state = 0", name: "index_party_invitations_one_active_code"
  end
end
