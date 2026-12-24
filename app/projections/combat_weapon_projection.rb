# Weapon offered during a combat: what is needed to choose and aim it, by
# explicit allow-list. Neither its restrictions nor its universe of origin.
class CombatWeaponProjection
  def self.call(weapon)
    { id: weapon.id, name: weapon.name, kind: weapon.kind, damage: weapon.damage, range: weapon.combat_range,
      range_type: weapon.range_type, area_shape: weapon.area_shape, area_size: weapon.area_size }
  end
end
