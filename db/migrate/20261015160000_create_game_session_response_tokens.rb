# Answer links of the session e-mails: one row per issued link, holding only the
# SHA-256 digest of its secret, the proposed answer (present or absent: "maybe"
# is answered in the application only), the expiry (start of the session at
# issue time) and the consumption date (single use). Links are credentials,
# not reference data: they go away with their session or their membership.
class CreateGameSessionResponseTokens < ActiveRecord::Migration[8.1]
  def change
    create_table :game_session_response_tokens do |t|
      t.references :game_session, null: false, foreign_key: { on_delete: :cascade }
      t.references :party_membership, null: false, foreign_key: { on_delete: :cascade }
      t.string :token_digest, null: false
      t.string :status, null: false
      t.datetime :expires_at, null: false
      t.datetime :consumed_at
      t.timestamps
    end

    add_index :game_session_response_tokens, :token_digest, unique: true
    add_check_constraint :game_session_response_tokens, "status IN ('present', 'absent')",
                         name: "game_session_response_tokens_status_link_only"
  end
end
