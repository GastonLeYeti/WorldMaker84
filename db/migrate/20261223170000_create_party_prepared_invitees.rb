# Guest list prepared by the game master at the step « Joueurs » of the
# creation of a party: a plain list of accounts, nothing is sent to them.
class CreatePartyPreparedInvitees < ActiveRecord::Migration[8.1]
  def change
    create_table :party_prepared_invitees do |t|
      t.references :party, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.timestamps
    end
    add_index :party_prepared_invitees, %i[party_id user_id], unique: true
  end
end
