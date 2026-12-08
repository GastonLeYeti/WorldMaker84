# Pseudo (display name) and readable identifier ("#GAN-1234", frozen, unique
# on the whole platform). Existing rows are backfilled from their e-mail local part.
class AddPseudoAndReadableIdToUsers < ActiveRecord::Migration[8.1]
  class MigrationUser < ActiveRecord::Base
    self.table_name = "users"
  end

  def up
    add_column :users, :pseudo, :string
    add_column :users, :readable_id, :string
    backfill_existing_users
    change_column_null :users, :pseudo, false
    change_column_null :users, :readable_id, false
    add_index :users, :readable_id, unique: true
  end

  def down
    remove_index :users, :readable_id
    remove_column :users, :readable_id
    remove_column :users, :pseudo
  end

  private

  def backfill_existing_users
    taken = Set.new
    MigrationUser.find_each do |user|
      pseudo = user.email.to_s.split("@").first.presence || "user"
      readable_id = loop do
        candidate = ReadableId.build(pseudo)
        break candidate if taken.add?(candidate)
      end
      user.update_columns(pseudo: pseudo, readable_id: readable_id)
    end
  end
end
