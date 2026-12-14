require "rails_helper"
require "json"

# Acceptance (TV screen data), criteria 1 and 3: the initial state of a valid
# screen is a white-list projection of what the table sees; a link never gives
# the data of another party; an account never reads the screen stream.
# Contract: spec/support/tv_screen_helpers.rb.
RSpec.describe "TV screen initial state", :tv_screen, type: :request do
  include AccountsHelpers
  include TvLinkHelpers
  include ActionCable::Channel::TestCase::Behavior

  before { self.class.tests TvChannel }

  let(:party) { create(:party, name: "Les Brumes d'Ys") }
  let(:other_party) { create(:party, name: "Le Secret de Q") }
  let(:gm) { create(:user, pseudo: "Maitresse") }
  let(:player) { create(:user, pseudo: "Maelle") }
  let(:other_gm) { create(:user, pseudo: "MJQ") }
  let(:other_player) { create(:user, pseudo: "Joueuse de Q") }

  before do
    create(:party_membership, :game_master, party: party, user: gm)
    create(:party_membership, :player, party: party, user: player)
    create(:party_membership, :game_master, party: other_party, user: other_gm)
    create(:party_membership, :player, party: other_party, user: other_player)
    use_test_queue_adapter
  end

  after { restore_queue_adapter }

  def link_for(target, owner)
    open_link(target, owner)
    TvLink.find_by!(party_id: target.id, revoked_at: nil)
  end

  def subscribe_screen(link, party_id: party.id)
    stub_connection current_user: nil, tv_link: link
    subscribe(party_id: party_id)
  end

  def initial_state = transmissions.map { |m| m.deep_stringify_keys }.find { |m| m["event"] == "initial_state" }

  describe "criterion 1: the initial state of a valid screen" do
    it "carries the party name and the exploration mode" do
      subscribe_screen(link_for(party, gm))

      expect(subscription).to be_confirmed
      expect(initial_state.fetch("party")).to eq("name" => "Les Brumes d'Ys", "mode" => "exploration")
    end

    it "carries the published map as the table sees it (TableProjection), without start point" do
      map, = published_map_with_pawns(party, [ player ])
      subscribe_screen(link_for(party, gm))

      expect(initial_state.fetch("map")).to eq(TableProjection.map_state(map).deep_stringify_keys)
      expect(initial_state.fetch("map").keys & %w[start_points start_point]).to be_empty
    end

    it "carries every pawn in sight of the online players with id, cell and character name only" do
      teammate = create(:user)
      _, pawns = published_map_with_pawns(party, [ player, teammate ])
      PartyPresence.register(party_id: party.id, kind: "party", user_id: player.id)
      subscribe_screen(link_for(party, gm))

      tokens = initial_state.fetch("tokens")
      expect(tokens.map { |t| t["id"] }).to match_array(pawns.map(&:id))
      expect(tokens).to all(satisfy { |t| t.keys.sort == TvScreenHelpers::PAWN_KEYS.sort })
      expect(tokens.map { |t| t["label"] }).to match_array(pawns.map { |p| p.character.name })
    end

    it "has no map key and no pawn key at all while the map is unpublished (draft never sent)" do
      map = create(:map_state, party: party, width: 5, height: 3, start_points: [ [ 2, 1 ] ])
      character = create(:character, party: party, user: player)
      create(:token_position, map_state: map, character: character, x: 0, y: 0)
      subscribe_screen(link_for(party, gm))

      expect(initial_state.keys).not_to include("map", "tokens")
      expect(JSON.generate(initial_state)).not_to match(/cells|start_points|#{Regexp.escape(character.name)}/)
    end

    it "has no map key and no pawn key when the party has no map" do
      subscribe_screen(link_for(party, gm))

      expect(initial_state.keys).not_to include("map", "tokens")
    end

    it "carries the 10 latest rolls, oldest first, authors named by pseudo, with style, composition, dice, total, critical" do
      rolls = Array.new(12) do |i|
        travel_to(Time.utc(2026, 12, 1, 10, i)) { create(:dice_roll, party: party, user: player, total: 3 + i, dice: [ { "sides" => 20, "value" => 3 + i, "kept" => true } ]) }
      end
      subscribe_screen(link_for(party, gm))

      sent = initial_state.fetch("rolls")
      expect(sent.map { |r| r["id"] }).to eq(rolls.last(10).map(&:id))
      expect(sent).to all(satisfy { |r| (r.keys - TvScreenHelpers::ROLL_KEYS).empty? })
      expect(sent.first).to include("author" => "Maelle", "total" => 5, "composition" => [ { "sides" => 20, "count" => 1 } ])
      expect(sent.first.keys).to include("author_dice_style", "dice", "critical")
    end

    it "carries an empty list of rolls when nobody rolled" do
      subscribe_screen(link_for(party, gm))

      expect(initial_state.fetch("rolls")).to eq([])
    end

    it "carries no hit point, character state, defense, verdict, e-mail, account id nor draft" do
      published_map_with_pawns(party, [ player ])
      create(:dice_roll, party: party, user: player)
      subscribe_screen(link_for(party, gm))

      expect(deep_keys(initial_state) & TvScreenHelpers::FORBIDDEN_KEYS).to be_empty
      raw = JSON.generate(initial_state)
      expect(raw).not_to include(player.email, gm.email)
      expect(raw).not_to match(/"(user|account)_id"/)
    end

    it "is transmitted to the subscriber alone, never broadcast" do
      link = link_for(party, gm)
      ActionCable.server.pubsub.clear
      subscribe_screen(link)

      expect(screen_messages(party)).to be_empty
    end
  end

  describe "criterion 3: cloisonnement" do
    it "gives nothing of party Q to the link of party P, whatever the party id asked" do
      published_map_with_pawns(other_party, [ other_player ])
      create(:dice_roll, party: other_party, user: other_player)
      subscribe_screen(link_for(party, gm), party_id: other_party.id)

      expect(subscription).to be_rejected
      expect(transmissions).to be_empty
    end

    it "sends the initial state of P without any datum of Q" do
      published_map_with_pawns(other_party, [ other_player ])
      create(:dice_roll, party: other_party, user: other_player)
      subscribe_screen(link_for(party, gm))

      expect(JSON.generate(initial_state)).not_to match(/Le Secret de Q|Joueuse de Q|MJQ/)
    end

    it "refuses an account, even the game master of the party, on the screen stream" do
      stub_connection current_user: gm, tv_link: nil
      subscribe(party_id: party.id)

      expect(subscription.streams).not_to include(screen_stream(party))
      expect(transmissions.map { |m| m.deep_stringify_keys["event"] }).not_to include("initial_state")
    end

    it "refuses a player of the party on the channel" do
      stub_connection current_user: player, tv_link: nil
      subscribe(party_id: party.id)

      expect(subscription).to be_rejected
    end

    it "transmits nothing to a revoked link" do
      link = link_for(party, gm)
      session = open_session
      login(session, gm)
      api(session, :delete, link_path(party))
      subscribe_screen(link.reload)

      expect(subscription).to be_rejected
      expect(transmissions).to be_empty
    end

    it "transmits nothing to an expired link" do
      link = link_for(party, gm)
      travel_to(Time.current + 13.hours) do
        subscribe_screen(link.reload)

        expect(subscription).to be_rejected
        expect(transmissions).to be_empty
      end
    end
  end
end
