# Attaches a party to its universe. The column stays nullable so that rows
# created before this migration remain valid; the model requires a universe on
# creation and whenever the reference changes. ON DELETE RESTRICT: a universe
# used by a party can never be deleted.
class AddUniverseToParties < ActiveRecord::Migration[8.1]
  def change
    add_reference :parties, :universe, null: true, foreign_key: { on_delete: :restrict }
  end
end
