# Factory of the DiceRoll model (Trello gcgAZVzP "Modèle DiceRoll : historique
# des lancers d'une partie").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones, following docs/architecture.md and docs/systeme-de-des.md):
# - table `dice_rolls`; `belongs_to :party` and `belongs_to :user` (the author
#   of the roll), both NOT NULL with a foreign key;
# - `mode`: string enum, NOT NULL, exactly two keys, "virtual" and "physical"
#   (a CHECK constraint refuses any other value in the database too);
# - `composition`: jsonb array NOT NULL of `{ "sides" => 20, "count" => 1 }`,
#   mixed rolls allowed (1d20 + 2d6); sides in 4, 6, 8, 10, 12, 20; count >= 1;
# - `modifier`: integer NOT NULL, default 0;
# - `advantage`: string enum NOT NULL, default "none", keys "none",
#   "advantage", "disadvantage"; `advantage_sides`: nullable integer, the die
#   type chosen for the advantage (required when advantage is not "none", and
#   present in the composition). ONE die of that type is thrown twice;
# - `dice`: jsonb array NOT NULL, every die actually thrown, the second throw
#   of the advantage included, as `{ "sides" => 20, "value" => 14, "kept" => true }`;
#   `total`: integer NOT NULL = sum of the kept values + modifier;
# - at most 10 entries in `dice` (the second throw counts), in virtual and in
#   physical mode: refused by validation;
# - append-only: a persisted roll is read-only (update / destroy raise
#   ActiveRecord::ReadOnlyRecord or are refused, nothing changes);
# - timestamps `created_at` stored in UTC; `DiceRoll.chronological` orders by
#   `created_at` then `id`;
# - `DiceRollPolicy` (role read from PartyMembership only): show? for the game
#   master and the players of the party of the roll; update? and destroy? false
#   for everybody; its `Scope` holds the rolls of the parties the user is a
#   member of, nothing for a visitor.
#
# The author is made a member of the party when the factory creates the roll
# and no membership exists yet.
FactoryBot.define do
  factory :dice_roll do
    party
    user
    mode { "virtual" }
    composition { [ { "sides" => 20, "count" => 1 } ] }
    modifier { 0 }
    advantage { "none" }
    advantage_sides { nil }
    dice { [ { "sides" => 20, "value" => 14, "kept" => true } ] }
    total { 14 }

    trait :physical do
      mode { "physical" }
    end

    before(:create) do |roll|
      next if PartyMembership.exists?(party_id: roll.party_id, user_id: roll.user_id)

      PartyMembership.create!(party: roll.party, user: roll.user, role: PartyMembership.roles.keys.find { |k| k.match?(/\A(player|joueur)\z/) })
    end
  end
end
