require "rails_helper"
require "json"

# Acceptance (TV screen data), criterion 2: rolls, pawn moves and map
# publications are also broadcast on the screen stream, in the filtered TV
# shape; nothing reserved to the game master reaches it; a cut or expired link
# receives nothing. Contract: spec/support/tv_screen_helpers.rb.
RSpec.describe "TV screen live broadcasts", :tv_screen, type: :request do
  include AccountsHelpers
  include TvLinkHelpers

  let(:party) { create(:party, name: "Les Brumes d'Ys") }
  let(:other_party) { create(:party) }
  let!(:gm) { create(:user) }
  let!(:player) { create(:user, pseudo: "Maelle") }
  let!(:other_gm) { create(:user) }
  let!(:other_player) { create(:user) }

  before do
    create(:party_membership, :game_master, party: party, user: gm)
    create(:party_membership, :player, party: party, user: player)
    create(:party_membership, :game_master, party: other_party, user: other_gm)
    create(:party_membership, :player, party: other_party, user: other_player)
    use_test_queue_adapter
    open_link(party, gm)
    ActionCable.server.pubsub.clear
  end

  after { restore_queue_adapter }

  describe "a roll (dice_rolled)" do
    before { sign_in_through_form(player) }

    it "is broadcast on the screen stream with the author pseudo, dice, total and critical, TvScreenHelpers::ROLL_KEYS only" do
      roll_one_d20

      message = screen_messages(party).find { |m| m["event"] == "dice_rolled" }
      expect(message).not_to be_nil
      expect(message.keys - TvScreenHelpers::ROLL_KEYS).to be_empty
      expect(message).to include("author" => "Maelle", "total" => DiceRoll.last.total)
      expect(message.keys).to include("dice", "composition", "critical", "author_dice_style")
      expect(deep_keys(message) & TvScreenHelpers::FORBIDDEN_KEYS).to be_empty
      expect(JSON.generate(message)).not_to include(player.email)
    end

    it "never reaches the screen stream of another party" do
      roll_one_d20

      expect(screen_messages(other_party)).to be_empty
    end
  end

  describe "a pawn move (token_moved)" do
    let!(:map_and_pawns) { published_map_with_pawns(party, [ player ]) }
    let(:map) { map_and_pawns[0] }
    let(:pawn) { map_and_pawns[1][0] }

    before do
      # Online, the player keeps his pawn in sight through the fog of war.
      PartyPresence.register(party_id: party.id, kind: "party", user_id: player.id)
      sign_in_through_form(player)
      ActionCable.server.pubsub.clear
    end

    it "is broadcast on the screen stream as token_id, x, y only" do
      send_json(:patch, "/parties/#{party.id}/token_positions/#{pawn.id}", { x: 3, y: 2 })

      expect(response).to be_successful
      moved = screen_messages(party).select { |m| m["event"] == "token_moved" }
      expect(moved).to eq([ { "event" => "token_moved", "token_id" => pawn.id, "x" => 3, "y" => 2 } ])
    end

    it "is not broadcast while the map is unpublished" do
      map.update_columns(published_at: nil)
      send_json(:patch, "/parties/#{party.id}/token_positions/#{pawn.id}", { x: 3, y: 2 })

      expect(screen_messages(party)).to be_empty
    end
  end

  describe "a map publication (map_published)" do
    let!(:map) { create(:map_state, party: party, width: 5, height: 3, start_points: [ [ 2, 1 ] ]) }
    let!(:character) { create(:character, party: party, user: player) }
    let!(:pawn) { create(:token_position, map_state: map, character: character, x: 1, y: 1) }

    it "is broadcast on the screen stream with the table map and the pawns, without start point" do
      PartyPresence.register(party_id: party.id, kind: "party", user_id: player.id)
      sign_in_through_form(gm)
      ActionCable.server.pubsub.clear
      send_json(:post, "/parties/#{party.id}/map/publish")

      expect(response).to be_successful
      message = screen_messages(party).find { |m| m["event"] == "map_published" }
      expect(message.fetch("map")).to eq(TableProjection.map_state(map.reload).deep_stringify_keys)
      expect(message.fetch("tokens")).to eq([ { "id" => pawn.id, "x" => 1, "y" => 1, "label" => character.name } ])
      expect(deep_keys(message) & TvScreenHelpers::FORBIDDEN_KEYS).to be_empty
    end
  end

  describe "nothing reserved to the game master reaches the screen stream" do
    it "does not broadcast the edit of an unpublished map" do
      create(:map_state, party: party, width: 5, height: 3)
      sign_in_through_form(gm)
      ActionCable.server.pubsub.clear
      send_json(:patch, "/parties/#{party.id}/map", { start_point: [ 1, 1 ] })

      expect(screen_messages(party)).to be_empty
    end

    it "shows no start point in the edit of a published map" do
      create(:map_state, :published, party: party, width: 5, height: 3)
      sign_in_through_form(gm)
      ActionCable.server.pubsub.clear
      send_json(:patch, "/parties/#{party.id}/map", { start_point: [ 1, 1 ] })

      expect(deep_keys(screen_messages(party)) & %w[start_points start_point]).to be_empty
    end
  end

  describe "a revoked or expired link" do
    it "receives nothing once the link is cut" do
      session = open_session
      login(session, gm)
      api(session, :delete, link_path(party))
      ActionCable.server.pubsub.clear
      sign_in_through_form(player)
      roll_one_d20

      expect(screen_messages(party)).to be_empty
    end

    it "receives nothing once the link is expired" do
      travel_to(Time.current + 13.hours) do
        sign_in_through_form(player)
        ActionCable.server.pubsub.clear
        roll_one_d20

        expect(screen_messages(party)).to be_empty
      end
    end
  end
end
