FactoryBot.define do
  # A valid principal map: an open 6 x 4 grid, no start point yet. Cell kinds
  # are looked up (see spec/support/map_state_helpers.rb), never spelled. A
  # map is unpublished unless the :published trait is used.
  factory :map_state do
    party
    width { 6 }
    height { 4 }
    cells do
      empty = MapState::CELL_KINDS.map(&:to_s).find { |key| key.match?(/empty|vide/) }
      Array.new(height) { Array.new(width) { empty } }
    end
    start_points { [] }

    # A map published to the players by the game master (Trello ULioS5NQ,
    # contract in spec/support/map_publication_helpers.rb).
    trait :published do
      published_at { Time.utc(2026, 11, 1, 9, 0, 0) }
    end
  end
end
