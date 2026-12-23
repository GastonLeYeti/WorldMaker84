# Factory of the CreatureToken model: an instance of a creature of the
# bestiary of the party's universe, standing on a cell of the party map.
# Contract at the top of spec/support/combat_helpers.rb. The model itself sets
# `number` and `current_hit_points` on create: the factory never gives them.
FactoryBot.define do
  factory :creature_token do
    map_state
    creature { association :creature, universe: map_state.party.universe }
    x { 0 }
    y { 0 }
  end
end
