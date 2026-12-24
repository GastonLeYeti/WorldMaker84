# Shape and size of the area weapons (docs/armes-et-inventaire.md, « Forme et
# taille d'une arme de zone »). The area weapons that existed before become
# circles of radius 1; any other item carries neither value, which the database
# guarantees as well.
class AddAreaShapeToArmories < ActiveRecord::Migration[8.1]
  # Null-safe on purpose: a CHECK whose value is NULL lets the row through.
  CONSISTENT = <<~SQL.squish.freeze
    CASE WHEN range_type IS NOT DISTINCT FROM 'area'
      THEN area_shape IS NOT NULL AND area_size IS NOT NULL AND (
        (area_shape = 'cell' AND area_size = 0) OR
        (area_shape IN ('cross', 'circle') AND area_size IN (1, 2, 3)) OR
        (area_shape = 'line' AND area_size IN (3, 5, 7)) OR
        (area_shape = 'cone' AND area_size IN (2, 3, 4)))
      ELSE area_shape IS NULL AND area_size IS NULL
    END
  SQL

  def up
    add_column :armories, :area_shape, :string
    add_column :armories, :area_size, :integer
    execute "UPDATE armories SET area_shape = 'circle', area_size = 1 WHERE range_type = 'area'"
    add_check_constraint :armories, CONSISTENT, name: "armories_area_shape_consistent"
  end

  def down
    remove_check_constraint :armories, name: "armories_area_shape_consistent"
    remove_column :armories, :area_size
    remove_column :armories, :area_shape
  end
end
