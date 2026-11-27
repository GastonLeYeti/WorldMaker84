class AddGenerationStatusToParties < ActiveRecord::Migration[8.1]
  def change
    add_column :parties, :status, :string, null: false, default: "generating"
    add_check_constraint :parties, "status IN ('generating', 'ready', 'failed')",
                         name: "parties_status_known"
  end
end
