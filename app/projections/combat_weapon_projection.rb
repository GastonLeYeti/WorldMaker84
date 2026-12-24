# Weapon offered during a combat: what is needed to choose and aim it, by
# explicit allow-list. Neither its restrictions nor its universe of origin.
class CombatWeaponProjection
  KEYS = %i[id name damage range range_type area_shape area_size].freeze

  def self.call(weapon) = KEYS.index_with { |key| weapon.public_send(key) }
end
