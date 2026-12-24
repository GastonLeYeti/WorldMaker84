# Factory of the Armory model (Trello UysqIGNg "Modèle Armory").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - table `armories` (model `Armory`) with `universe_id` (NOT NULL, foreign
#   key, `belongs_to :universe`), `source_universe_id` (optional, foreign key,
#   `belongs_to :source_universe, class_name: "Universe", optional: true`),
#   `name` (text, required, not unique) and `range_type` (required string
#   enum with the values "targeted" and "area"; an unknown or missing value
#   is a validation error, not an exception: `enum ..., validate: true`);
# - two independent restrictions: `all_races` and `all_jobs` (booleans, NOT
#   NULL, true by default). When false, the allowed list is read from the
#   collections `allowed_races` and `allowed_jobs` (has_many through join
#   tables, storage at the developer's choice). Every race / job of a list
#   must belong to the armory universe, else the armory is invalid with an
#   error on `:allowed_races` / `:allowed_jobs`;
# - `Armory#equippable_by?(race:, job:)`: the server-side rule of
#   docs/armes-et-inventaire.md (all/all: free; all races + job list: job in
#   the list; race list + all jobs: race in the list; both lists: race OR job
#   in the lists);
# - `ArmoryPolicy` / `ArmoryPolicy::Scope`: same walls as RacePolicy (rights
#   inherited from the universe).
#
# Weapon attributes (Trello DHJZ3YGp "Armory : attributs d'arme"):
# - `kind` (string, English keys "melee", "ranged", "thrown", "explosive",
#   "power"; any other value is a validation error on `:kind`, no exception);
# - `damage` (string, optional, "NdM" or "NdM+B" with B >= 0, error on
#   `:damage`), `range` (integer, optional, >= 1, error on `:range`) and
#   `rarity` (string, optional, English keys "common", "uncommon", "rare",
#   "epic", "legendary", error on `:rarity`);
# - `range_type` becomes nullable in the database (CHECK: known value or
#   NULL); the model ties it to the kind: melee has none, explosive is always
#   area, ranged and thrown are targeted or area, power is free (targeted,
#   area or none). A mismatch is an error on `:range_type`;
# - French labels in config/locales/fr.yml under the Rails enum convention
#   `activerecord.attributes.armory/kind.<key>` and
#   `activerecord.attributes.armory/rarity.<key>`
#   (`Armory.human_attribute_name("rarity.uncommon")`);
# - `Armory.rarity_from_label(label)`: the conversion used by the seed loader,
#   from a draft label ("commun", "peu commun", "rare", "épique",
#   "légendaire") to its key.
#
# Item category and armor value (Trello 3iDPXILm "Armory : catégorie d'objet"):
# - `category` (string, required, English keys "weapon" and "armor"; a missing
#   or unknown value is a validation error on `:category`, no exception);
# - `armor_value` (integer, required, >= 0, always 0 for a weapon; error on
#   `:armor_value`);
# - the same rules as database constraints (NOT NULL and CHECK), so that a
#   direct write is refused too;
# - items existing before the migration become weapons of armor value 0.
#
# Shape of the area weapons (contract: spec/support/tactical_combat_helpers.rb):
# an area weapon carries `area_shape` and `area_size`, a circle of radius 1 by
# default here; any other item carries neither. An explicit value always wins.
# The base factory builds a weapon; `:weapon` and `:armor` name both kinds.
FactoryBot.define do
  factory :armory do
    universe
    sequence(:name) { |n| "Armory #{n}" }
    kind { "ranged" }
    range_type { "targeted" }
    all_races { true }
    all_jobs { true }
    category { "weapon" }
    armor_value { 0 }
    area_shape { range_type.to_s == "area" ? "circle" : nil }
    area_size { range_type.to_s == "area" ? 1 : nil }

    factory :weapon

    factory :armor do
      sequence(:name) { |n| "Armure #{n}" }
      category { "armor" }
      armor_value { 2 }
      kind { "melee" }
      range_type { nil }
    end

    trait :official do
      universe factory: %i[universe official]
    end

    trait :area do
      range_type { "area" }
    end

    trait :melee do
      kind { "melee" }
      range_type { nil }
    end

    trait :explosive do
      kind { "explosive" }
      range_type { "area" }
    end
  end
end
