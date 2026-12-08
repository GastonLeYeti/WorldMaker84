# Factory of the Skill model (Trello qq4i8wcL "Modèle Skill : pool global de
# compétences, en lecture seule pour tous").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - table `skills` with `name` (text, NOT NULL, unique regardless of case, also
#   enforced by a unique index in the database, e.g. on lower(name)) and an
#   optional `description` (text);
# - no reference to a universe at all (no universe_id column, no foreign key,
#   no association): the pool is global;
# - `SkillPolicy`: index? and show? for any signed-in account, create?,
#   update? and destroy? for nobody (no administration role exists); its
#   `Scope` resolves the whole pool for any signed-in account, nothing for a
#   visitor.
# The 20 names are seeded by another ticket (2l0GCSud): the names below are
# test data only.
FactoryBot.define do
  factory :skill do
    sequence(:name) { |n| "Skill #{n}" }
    description { nil }
  end
end
