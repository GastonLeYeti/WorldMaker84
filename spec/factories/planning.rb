FactoryBot.define do
  # Planning data model factories. Enum values are looked up by pattern so that
  # the specs never spell them (see spec/support/planning_helpers.rb).
  factory :game_session do
    party
    author { association :user }
    # Relative to the (possibly frozen) clock: a fixed date would become past.
    starts_at { 3.weeks.from_now.utc.change(hour: 18) }
    duration_minutes { 180 }
    location { GameSession.locations.keys.find { |key| key.match?(/online|en_ligne/) } }

    after(:build) do |game_session|
      next if game_session.party.nil? || game_session.party.role_of(game_session.author) == "gm"

      create(:party_membership, :game_master, party: game_session.party, user: game_session.author)
    end
  end

  factory :game_session_attendance do
    game_session
    party_membership { association :party_membership, :player, party: game_session.party }
    status { GameSessionAttendance.statuses.keys.find { |key| key.match?(/\Apresent/) } }
  end

  factory :notification_preference do
    user
    category { NotificationPreference.categories.keys.first }
    enabled { true }
  end
end
