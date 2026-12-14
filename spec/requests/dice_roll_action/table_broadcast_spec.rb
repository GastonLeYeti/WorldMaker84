require "rails_helper"
require "json"

# Acceptance (Trello S2EBNm0Q), criterion 5 and the broadcast decisions: both
# kinds of roll enter the same history and reach the game master and the table.
RSpec.describe "Dice roll broadcast", :dice_roll_action, type: :request do
  include AccountsHelpers

  let(:party) { create(:party, :ready) }
  let(:other_party) { create(:party, :ready) }
  let!(:game_master) { gm_of_party(party) }
  let!(:player_a) { player_of_party(party) }
  let!(:player_b) { player_of_party(party) }

  around { |example| with_forgery_protection { example.run } }

  def as(account) = sign_in_through_form(account)

  describe "criterion 5: 2d6 + 1 by a player and a physical d20 at 14 by another" do
    before do
      script_dice(3, 4)
      as(player_a)
      post_roll(roll_path(party), virtual_body(composition: [ group(6, 2) ], modifier: 1))
      @virtual = json_body
      delete "/users/sign_out", headers: { "X-CSRF-Token" => session_csrf_token }
      as(player_b)
      post_roll(physical_roll_path(party), physical_body(dice: [ [ 20, 14 ] ]), clear: false)
      @physical = json_body
    end

    it "records both in the same history, with their own mode and author" do
      history = DiceRoll.where(party_id: party.id).chronological

      expect(history.map(&:mode)).to eq(%w[virtual physical])
      expect(history.map(&:user_id)).to eq([ player_a.id, player_b.id ])
      expect(history.map(&:total)).to eq([ 8, 14 ])
    end

    it "broadcasts each roll to the game master and to the table, in order" do
      [ gm_stream_of(party), table_stream_of(party) ].each do |stream|
        events = roll_events(stream)
        expect(events.map { |event| event.slice("id", "mode", "total") })
          .to eq([ @virtual, @physical ].map { |roll| roll.slice("id", "mode", "total") })
      end
    end

    it "returns the roll as 201 JSON with its mode" do
      expect(@virtual.values_at("mode", "total")).to eq([ "virtual", 8 ])
      expect(@physical.values_at("mode", "total")).to eq([ "physical", 14 ])
    end
  end

  describe "the event" do
    before do
      script_dice(3, 4)
      as(player_a)
      post_roll(roll_path(party), virtual_body(composition: [ group(6, 2) ], modifier: 1))
    end

    it "reaches both audiences with the same content" do
      gm_event = roll_events(gm_stream_of(party)).last
      table_event = roll_events(table_stream_of(party)).last

      expect(gm_event).to be_present
      expect(table_event).to eq(gm_event)
    end

    it "carries the roll: author, composition, dice, modifier, advantage and total" do
      event = roll_events(table_stream_of(party)).last

      expect(event).to include("id" => DiceRoll.last.id, "mode" => "virtual", "composition" => [ group(6, 2) ],
                               "modifier" => 1, "advantage" => "none", "total" => 8)
      expect(event["dice"].map { |d| d["value"] }).to eq([ 3, 4 ])
    end

    it "names the author by his readable name, never by an e-mail address" do
      raw = (broadcasts(gm_stream_of(party)) + broadcasts(table_stream_of(party))).join + response.body

      expect(roll_events(table_stream_of(party)).last["author"]).to eq(player_a.pseudo)
      expect(raw).not_to include(player_a.email)
      expect(raw).not_to match(/@example\.com/)
    end

    it "only holds the allowed keys, the required ones included" do
      event = roll_events(table_stream_of(party)).last

      expect(event.keys - DiceRollActionHelpers::ROLL_EVENT_KEYS).to be_empty
      expect(DiceRollActionHelpers::REQUIRED_ROLL_EVENT_KEYS - event.keys).to be_empty
    end

    it "is saved before it is broadcast and never reaches the streams of another party" do
      expect(DiceRoll.exists?(roll_events(table_stream_of(party)).last["id"])).to be(true)
      expect(all_broadcasts.keys.grep(/party:#{other_party.id}:/)).to be_empty
    end
  end

  it "decision 9: a mixed 1d20 + 2d6 roll keeps the composition and sums every die" do
    script_dice(5, 6, 2)
    as(game_master)

    post_roll(roll_path(party), virtual_body(composition: [ group(20, 1), group(6, 2) ], modifier: 2))

    expect(response).to have_http_status(:created)
    expect(DiceRoll.last.composition).to eq([ group(20, 1), group(6, 2) ])
    expect(DiceRoll.last.total).to eq(15)
    expect(roll_events(table_stream_of(party)).last["composition"]).to eq([ group(20, 1), group(6, 2) ])
  end

  it "broadcasts a physical entry on both audiences with its author's readable name" do
    as(player_a)
    post_roll(physical_roll_path(party), physical_body(dice: [ [ 20, 14 ] ]))

    expect(roll_events(gm_stream_of(party)).last).to include("mode" => "physical", "author" => player_a.pseudo)
    expect(roll_events(table_stream_of(party)).last).to include("mode" => "physical", "author" => player_a.pseudo)
  end
end
