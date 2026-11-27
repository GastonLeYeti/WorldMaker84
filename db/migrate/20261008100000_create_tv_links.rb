# TV mode links: one secret URL per party, stored as a digest only. The
# partial unique index guarantees at most one non-revoked link per party.
class CreateTvLinks < ActiveRecord::Migration[8.1]
  def change
    create_table :tv_links do |t|
      t.references :party, null: false, foreign_key: { on_delete: :restrict }
      t.string :secret_digest, null: false
      t.datetime :expires_at, null: false
      t.datetime :revoked_at
      t.timestamps
    end

    add_index :tv_links, :secret_digest, unique: true
    add_index :tv_links, :party_id, unique: true, where: "revoked_at IS NULL", name: "index_tv_links_one_unrevoked_per_party"
  end
end
