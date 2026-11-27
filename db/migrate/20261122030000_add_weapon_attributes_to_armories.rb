# Weapon attributes of an arsenal item (kind, damage, range in cells, rarity)
# and a nullable range type (a melee weapon has none). All new columns are
# optional so that existing rows stay valid unchanged.
class AddWeaponAttributesToArmories < ActiveRecord::Migration[8.1]
  KINDS = %w[melee ranged thrown explosive power].freeze
  RARITIES = %w[common uncommon rare epic legendary].freeze

  KIND_RANGE_TYPE_RULE = <<~SQL.squish.freeze
    kind IS NULL OR kind = 'power'
    OR (kind = 'melee' AND range_type IS NULL)
    OR (kind = 'explosive' AND range_type = 'area')
    OR (kind IN ('ranged', 'thrown') AND range_type IS NOT NULL)
  SQL

  def up
    add_column :armories, :kind, :string
    add_column :armories, :damage, :string
    add_column :armories, :range, :integer
    add_column :armories, :rarity, :string

    change_column_null :armories, :range_type, true
    remove_check_constraint :armories, name: "armories_range_type_known"
    add_check_constraint :armories, "range_type IS NULL OR range_type IN ('targeted', 'area')",
                         name: "armories_range_type_known"
    add_check_constraint :armories, "kind IS NULL OR kind IN (#{quoted(KINDS)})", name: "armories_kind_known"
    add_check_constraint :armories, "rarity IS NULL OR rarity IN (#{quoted(RARITIES)})",
                         name: "armories_rarity_known"
    add_check_constraint :armories, "damage IS NULL OR damage ~ '^[1-9][0-9]*d[1-9][0-9]*(\\+[0-9]+)?$'",
                         name: "armories_damage_format"
    add_check_constraint :armories, "range IS NULL OR range >= 1", name: "armories_range_positive"
    add_check_constraint :armories, KIND_RANGE_TYPE_RULE, name: "armories_kind_range_type_consistent"
  end

  def down
    remove_check_constraint :armories, name: "armories_kind_range_type_consistent"
    remove_check_constraint :armories, name: "armories_range_positive"
    remove_check_constraint :armories, name: "armories_damage_format"
    remove_check_constraint :armories, name: "armories_rarity_known"
    remove_check_constraint :armories, name: "armories_kind_known"
    remove_check_constraint :armories, name: "armories_range_type_known"

    # Lossy by nature: items without a range type get the former default.
    execute "UPDATE armories SET range_type = 'targeted' WHERE range_type IS NULL"
    change_column_null :armories, :range_type, false
    add_check_constraint :armories, "range_type IN ('targeted', 'area')", name: "armories_range_type_known"

    remove_column :armories, :rarity
    remove_column :armories, :range
    remove_column :armories, :damage
    remove_column :armories, :kind
  end

  private

  def quoted(values) = values.map { |value| connection.quote(value) }.join(", ")
end
