class AddClosedAtToParties < ActiveRecord::Migration[8.1]
  def change
    add_column :parties, :closed_at, :datetime
    add_check_constraint :parties, "closed_at IS NULL OR status = 'ready'",
                         name: "parties_closed_only_when_ready"
  end
end
