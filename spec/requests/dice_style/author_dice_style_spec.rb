require "rails_helper"
require "json"

# Acceptance (dice style preference), seen by everyone at the table: the
# author's style is exposed as author_dice_style { color, finish } in the roll
# projection (HTTP answer, broadcast event, history), allow-listed, never next
# to an e-mail; another table never receives it.
RSpec.describe "Author dice style in rolls", :dice_roll_action, type: :request do
  include AccountsHelpers

  let(:party) { create(:party, :ready) }
  let(:other_party) { create(:party, :ready) }
  let!(:game_master) { gm_of_party(party) }
  let!(:author) { player_of_party(party).tap { |u| u.update!(dice_color: "violet", dice_finish: "nacre") } }
  let!(:other_table_player) { player_of_party(other_party) }

  around { |example| with_forgery_protection { example.run } }

  describe "DiceRollProjection" do
    let(:roll) { create(:dice_roll, party: party, user: author) }

    it "exposes exactly { color, finish } of the author under author_dice_style" do
      expect(DiceRollProjection.call(roll)[:author_dice_style]).to eq({ color: "violet", finish: "nacre" })
    end

    it "uses accent and mat for an author who never set a style" do
      plain = player_of_party(party)
      expect(DiceRollProjection.call(create(:dice_roll, party: party, user: plain))[:author_dice_style])
        .to eq({ color: "accent", finish: "mat" })
    end

    it "never carries the e-mail, readable id or internal id of the author, anywhere in the payload" do
      json = DiceRollProjection.call(roll).to_json
      expect(json).not_to include(author.email)
      expect(json).not_to include(author.readable_id)
      expect(json).not_to match(/"user_id"|"email"|"readable_id"/)
    end

    it "keeps the author named by his pseudo" do
      expect(DiceRollProjection.call(roll)[:author]).to eq(author.pseudo)
    end
  end

  describe "a virtual roll by the author" do
    before do
      script_dice(7)
      sign_in_through_form(author)
      post_roll(roll_path(party), virtual_body)
    end

    it "answers with the style of the author" do
      expect(JSON.parse(response.body)["author_dice_style"]).to eq({ "color" => "violet", "finish" => "nacre" })
    end

    it "broadcasts the style to the game master and to the table" do
      [ gm_stream_of(party), table_stream_of(party) ].each do |stream|
        expect(roll_events(stream).map { |e| e["author_dice_style"] }).to eq([ { "color" => "violet", "finish" => "nacre" } ])
      end
    end

    it "uses the style at the moment of the broadcast, not a forged one" do
      expect(roll_events(table_stream_of(party)).first["author_dice_style"].keys).to contain_exactly("color", "finish")
    end

    it "sends nothing, style included, to the streams of another table" do
      expect(roll_events(table_stream_of(other_party))).to be_empty
      expect(roll_events(gm_stream_of(other_party))).to be_empty
    end
  end

  describe "a forged style in the roll request" do
    it "is ignored: the style comes from the account of the author" do
      script_dice(7)
      sign_in_through_form(author)
      post_roll(roll_path(party), virtual_body.merge(author_dice_style: { color: "blood", finish: "metal" },
                                                       dice_color: "blood", dice_finish: "metal"))

      expect(JSON.parse(response.body)["author_dice_style"]).to eq({ "color" => "violet", "finish" => "nacre" })
    end
  end

  describe "a player of another table" do
    it "cannot read the style by forging a roll on this table: 404, no payload" do
      sign_in_through_form(other_table_player)
      post_roll(roll_path(party), virtual_body)

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include("violet")
    end
  end
end
