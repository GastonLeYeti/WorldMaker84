# Factory of the Character model (Trello l6NFjq2Y "Modele Character").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - table `characters`; `belongs_to :party`, `:user`, `:race`, `:job` and
#   `:bonus_skill` (class Skill), all NOT NULL with a foreign key (ON DELETE
#   RESTRICT); `Race` and `Job` declare `has_many :characters` with
#   `dependent: :restrict_with_error`;
# - one Integer column per fixed characteristic, NOT NULL: `strength_points`,
#   `dexterity_points`, `constitution_points`, `intelligence_points`,
#   `wisdom_points`, `charisma_points` (Character::POINT_COLUMNS lists them);
#   CHECK constraints in the database: each one >= 0 and their sum = 6;
# - unique index on (party_id, user_id);
# - validations: race and job belong to the universe of the party; the sum of
#   the points is exactly 6; no negative point; a bonus skill is required;
# - no column that copies the own skill of the race or of the job;
# - `CharacterPolicy` (never derived from the account, only from the
#   PartyMembership of the party): show? for the owner and for the game
#   master of the party; create? and update? for the owner only, who must be a
#   player of the party; destroy? for nobody; nothing for a visitor. Its
#   `Scope` holds the characters of the user plus all those of the parties he
#   is game master of; nothing for a visitor.
#
# Character name (Trello GRKN6QQO "Nom de personnage"):
# - String column `name` on `characters`; `Character::NAME_MAX_LENGTH` = 30;
#   leading / trailing spaces are removed on assignment (normalizes) or
#   before validation; the name is required and at most 30 characters once
#   stripped; the JSON / HTML creation reads it from the `name` parameter and
#   refuses it under the `name` error key;
# - the pawn label of GmProjection / TableProjection is the character name.
# The factory gives a default name that never equals a pseudo of the users
# factory ("Player<n>"), only once the column exists; a nil name is replaced
# at build, so a spec testing a missing name sets it after the build.
FactoryBot.define do
  sequence(:character_name) { |n| "Héros #{n}" }

  factory :character do
    party
    user
    race { association :race, universe: party.universe }
    job { association :job, universe: party.universe }
    bonus_skill { association :skill }
    strength_points { 2 }
    dexterity_points { 2 }
    constitution_points { 2 }
    intelligence_points { 0 }
    wisdom_points { 0 }
    charisma_points { 0 }

    # The owner is a player of the party, as a real sheet requires.
    after(:build) do |character|
      character.name = FactoryBot.generate(:character_name) if character.has_attribute?(:name) && character.name.nil?
      next if character.party.nil? || character.user.nil?

      unless PartyMembership.exists?(party: character.party, user: character.user)
        character.party.save! if character.party.new_record?
        character.user.save! if character.user.new_record?
        PartyMembership.create!(party: character.party, user: character.user, role: "player")
      end
    end
  end
end
