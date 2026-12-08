# Contract asked of the developer (ticket "Modele PartyInvitation"):
# - model `PartyInvitation` with `belongs_to :party`, `belongs_to :creator`
#   (User, the game master of the party), optional `belongs_to :invited_user`
#   (User), an enum `kind` (nominative / code) and an enum `state` (pending,
#   accepted, declined, revoked), and a string `code` (nil for a nominative
#   invitation). Enum keys are looked up by pattern: nominative|named, code,
#   pending|en_attente, accepted|acceptee, declined|refusee, revoked|revoquee;
# - `PartyInvitation.issue_code(party:, creator:)` creates a pending code
#   invitation with a fresh random code and revokes the previous active one;
# - `PartyInvitationPolicy` (show?, index?, create?, revoke?, Scope), scope and
#   rights described in spec/policies/party_invitation_policy_spec.rb.
FactoryBot.define do
  factory :party_invitation do
    party
    creator { association :user }
    invited_user { association :user }
    kind { PartyInvitation.kinds.keys.find { |key| key.match?(/nominative|named/) } }
    state { PartyInvitation.states.keys.find { |key| key.match?(/pending|en_attente/) } }
    code { nil }

    transient { skip_gm_membership { false } }

    # The creator is the game master of the party (unless the example sets up
    # a creator who is deliberately not the game master).
    after(:build) do |invitation, evaluator|
      next if evaluator.skip_gm_membership || invitation.party.nil? || invitation.party.role_of(invitation.creator) == "gm"

      create(:party_membership, :game_master, party: invitation.party, user: invitation.creator)
    end

    trait :code do
      kind { PartyInvitation.kinds.keys.find { |key| key.match?(/\Acode\z/) } }
      invited_user { nil }
      code { SecureRandom.alphanumeric(16) }
    end

    trait :accepted do
      state { PartyInvitation.states.keys.find { |key| key.match?(/accepted|acceptee/) } }
    end

    trait :declined do
      state { PartyInvitation.states.keys.find { |key| key.match?(/declined|refusee/) } }
    end

    trait :revoked do
      state { PartyInvitation.states.keys.find { |key| key.match?(/revoked|revoquee/) } }
    end
  end
end
