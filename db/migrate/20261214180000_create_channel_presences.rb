# One row per open channel subscription (a browser tab of a member, or a TV
# screen), refreshed by a server-side timer. A row only counts while
# expires_at is in the future, so a subscription lost by a crashed process
# stops counting by itself. The rows are ephemeral, not a referential: they
# go away with their party or account.
class CreateChannelPresences < ActiveRecord::Migration[8.1]
  def change
    create_table :channel_presences do |t|
      t.references :party, null: false, foreign_key: { on_delete: :cascade }
      t.references :user, foreign_key: { on_delete: :cascade }
      t.string :kind, null: false
      t.string :connection_key, null: false
      t.datetime :expires_at, null: false
      t.timestamps
    end

    add_index :channel_presences, :connection_key, unique: true
    add_index :channel_presences, :expires_at
    add_index :channel_presences, %i[party_id kind user_id]
    add_check_constraint :channel_presences, "kind IN ('party', 'tv')", name: "channel_presences_kind_known"
    add_check_constraint :channel_presences, "(kind = 'party') = (user_id IS NOT NULL)", name: "channel_presences_user_for_party_only"
  end
end
