# Factories of the Race and Job models (Trello ZIasTWZS "Modèles Race et
# Métier (Job) : modificateurs sur les 6 caractéristiques et compétence
# propre").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones). Race and
# Job share the same schema, in tables `races` and `jobs`:
# - `universe_id` (NOT NULL, foreign key to universes, `belongs_to :universe`);
# - `source_universe_id` (optional, foreign key to universes,
#   `belongs_to :source_universe, class_name: "Universe", optional: true`);
# - `name` (text, required, NOT unique: two "Humain" may coexist);
# - `own_skill` (text, required): the free-text own skill, distinct from the
#   global Skill pool;
# - one signed Integer modifier per fixed characteristic, NOT NULL, 0 by
#   default: `strength_modifier`, `dexterity_modifier`,
#   `constitution_modifier`, `intelligence_modifier`, `wisdom_modifier`,
#   `charisma_modifier`; no other modifier column, no link to the Skill pool;
# - `RacePolicy` / `JobPolicy`: show? when the universe is visible (official,
#   or owned by the user); create?, update?, destroy? only for the owner of a
#   non official universe; nothing for a visitor. Their `Scope` lists the
#   records of the visible universes only (as UniversePolicy::Scope).
#
# Hit die of a job (Trello Ll4LUP4e, option B): column `jobs.hit_die`, a
# string among "d6", "d8", "d10", "d12" (Job::HIT_DICE is free to name), required
# and validated on Job (error on :hit_die). The factory gives "d8" once the
# column exists; the respond_to? guard only keeps the suite loadable before
# the migration and may be reduced to `hit_die { "d8" }` afterwards.
FactoryBot.define do
  factory :race do
    universe
    sequence(:name) { |n| "Race #{n}" }
    own_skill { "Sees in the dark." }

    trait :official do
      universe factory: %i[universe official]
    end
  end

  factory :job do
    universe
    sequence(:name) { |n| "Job #{n}" }
    own_skill { "Skins the animals it hunts." }

    after(:build) do |job|
      job.hit_die ||= "d8" if job.respond_to?(:hit_die=)
    end

    trait :official do
      universe factory: %i[universe official]
    end
  end
end
