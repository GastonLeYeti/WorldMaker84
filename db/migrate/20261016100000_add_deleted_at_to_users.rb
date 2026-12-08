# Account deletion anonymises the row instead of removing it (memberships and
# the readable identifier are kept): deleted_at (UTC) marks such an account,
# which can never authenticate again.
class AddDeletedAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :deleted_at, :datetime
  end
end
