# Factory of the Creature model (Trello HtQqdZSn "Modèle Creature").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - table `creatures` (model `Creature`) with `universe_id` (NOT NULL, foreign
#   key, `belongs_to :universe`), `source_universe_id` (optional, foreign key,
#   `belongs_to :source_universe, class_name: "Universe", optional: true`, as
#   Armory), and no column nor foreign key towards `parties`;
# - `name` (required), `description` (text, optional);
# - the six fixed characteristics as integer columns `strength`, `dexterity`,
#   `constitution`, `intelligence`, `wisdom`, `charisma`: required integers
#   from 1 to 30 inclusive, error on the column otherwise;
# - `hit_points`: required integer from 1 to 999 inclusive;
# - `behavior`: short text of 280 characters at most, error on `:behavior`;
# - `rarity`: required string, English keys "common", "uncommon", "rare",
#   "epic", "legendary" only (a French label is refused by the model with an
#   error on `:rarity`, and by the database); French labels in
#   config/locales/fr.yml under `activerecord.attributes.creature/rarity.<key>`
#   (`Creature.human_attribute_name("rarity.rare")`), the convention of
#   Armory (Trello DHJZ3YGp);
# - `name` unique within a universe (validation error on `:name`, and a unique
#   index on universe and name); the same name is allowed in two universes;
# - `CreaturePolicy` / `CreaturePolicy::Scope`: the walls of the universe
#   (UniverseContentPolicy, as RacePolicy and ArmoryPolicy).
FactoryBot.define do
  factory :creature do
    universe
    sequence(:name) { |n| "Creature #{n}" }
    description { "Une bête des marais." }
    strength { 12 }
    dexterity { 10 }
    constitution { 14 }
    intelligence { 3 }
    wisdom { 8 }
    charisma { 5 }
    hit_points { 22 }
    behavior { "Attaque quiconque approche de son nid." }
    rarity { "common" }

    trait :official do
      universe factory: %i[universe official]
    end
  end
end
