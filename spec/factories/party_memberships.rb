FactoryBot.define do
  # The role is the key of the PartyMembership.roles enum. Traits name the two
  # contextual roles so that later specs never spell the enum values.
  factory :party_membership do
    user
    party
    role { PartyMembership.roles.keys.find { |key| key.match?(/\A(gm|mj|game_master)\z/) } }

    trait :game_master do
      role { PartyMembership.roles.keys.find { |key| key.match?(/\A(gm|mj|game_master)\z/) } }
    end

    trait :player do
      role { PartyMembership.roles.keys.find { |key| key.match?(/\A(player|joueur)\z/) } }
    end
  end
end
