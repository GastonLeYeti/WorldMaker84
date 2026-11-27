# Lockable columns (ADR-10): the failed-attempt counter and the lock time.
# Unlocking is by time only, so no unlock token column is needed.
class AddLockableToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :failed_attempts, :integer, default: 0, null: false
    add_column :users, :locked_at, :datetime
  end
end
