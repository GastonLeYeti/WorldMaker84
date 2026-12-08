# Factory of the Universe model (ticket "Modèle Universe").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - table `universes` with `name` (text, required), `official` (boolean, not
#   null, false by default) and `owner_id` (the account of the game master,
#   `belongs_to :owner, class_name: "User"`, optional at the association level
#   so that the validation, not the association, states the rule);
# - an official universe has no owner; any other universe has one;
# - an official universe is read only once saved (seeds create it, nobody
#   changes it afterwards);
# - `UniversePolicy` with `show?`, `update?`, `destroy?` and a `Scope`.
FactoryBot.define do
  factory :universe do
    sequence(:name) { |n| "Universe #{n}" }
    official { false }
    association :owner, factory: :user

    # Seed universe: no owner, never modified afterwards.
    trait :official do
      official { true }
      owner { nil }
    end

    # Blank universe of a game master: only the engine, no referential content.
    trait :blank do
      official { false }
    end
  end
end
