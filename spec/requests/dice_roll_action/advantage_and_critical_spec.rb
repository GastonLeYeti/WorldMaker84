require "rails_helper"
require "json"

# Acceptance (Trello S2EBNm0Q), decisions 8 and 29: the advantage applies to ONE
# die of a chosen type; a natural 20 / 1 on the KEPT d20 is a critical success /
# failure, computed by the server and exposed in the response and the event.
# The random source is scripted, so every face is known.
RSpec.describe "Advantage and critical results", :dice_roll_action, type: :request do
  include AccountsHelpers

  let(:party) { create(:party, :ready) }
  let!(:player) { player_of_party(party) }

  around { |example| with_forgery_protection { example.run } }

  before { sign_in_through_form(player) }

  def roll(faces, **body)
    script_dice(*faces)
    post_roll(roll_path(party), virtual_body(**body))
  end

  def expect_critical(value)
    expect(response).to have_http_status(:created)
    expect(json_body["critical"]).to eq(value)
    expect(roll_events(table_stream_of(party)).last["critical"]).to eq(value)
    expect(roll_events(gm_stream_of(party)).last["critical"]).to eq(value)
  end

  describe "decision 29: critical results" do
    it "flags a natural 20 on a d20 as a critical success" do
      roll([ 20 ], modifier: 3)

      expect_critical("success")
      expect(json_body["total"]).to eq(23)
    end

    it "flags a natural 1 on a d20 as a critical failure" do
      roll([ 1 ], modifier: 3)

      expect_critical("failure")
      expect(json_body["total"]).to eq(4)
    end

    it "flags nothing for another face of the d20" do
      roll([ 19 ])

      expect_critical(nil)
    end

    it "flags nothing for a 20 on a d12 or a 1 on a d6 (no d20 in the roll)" do
      roll([ 12 ], composition: [ group(12, 1) ])
      expect_critical(nil)

      roll([ 1 ], composition: [ group(6, 1) ])
      expect_critical(nil)
    end

    it "reads the critical on the d20 of a mixed roll, not on the other dice" do
      roll([ 5, 6, 1 ], composition: [ group(20, 1), group(6, 2) ])

      expect_critical(nil)
    end

    it "reads the critical on the kept d20 with an advantage: 1 and 20 keep the 20" do
      roll([ 1, 20 ], advantage: "advantage", advantage_sides: 20)

      expect_critical("success")
      expect(json_body["total"]).to eq(20)
    end

    it "reads the critical on the kept d20 with an advantage: a natural 1 thrown away is no failure" do
      roll([ 1, 7 ], advantage: "advantage", advantage_sides: 20)

      expect_critical(nil)
      expect(json_body["total"]).to eq(7)
    end

    it "reads the critical on the kept d20 with a disadvantage: 20 and 1 keep the 1" do
      roll([ 20, 1 ], advantage: "disadvantage", advantage_sides: 20)

      expect_critical("failure")
      expect(json_body["total"]).to eq(1)
    end

    it "reads the critical on the kept d20 with a disadvantage: a natural 20 thrown away is no success" do
      roll([ 20, 9 ], advantage: "disadvantage", advantage_sides: 20)

      expect_critical(nil)
      expect(json_body["total"]).to eq(9)
    end
  end

  describe "decision 8: the advantage applies to one die of the chosen type" do
    it "throws a d20 twice and keeps the best, both throws are visible in the dice" do
      roll([ 4, 17 ], modifier: 1, advantage: "advantage", advantage_sides: 20)

      expect(response).to have_http_status(:created)
      expect(json_body["dice"]).to contain_exactly(
        { "sides" => 20, "value" => 4, "kept" => false }, { "sides" => 20, "value" => 17, "kept" => true }
      )
      expect(json_body.values_at("advantage", "advantage_sides", "total")).to eq([ "advantage", 20, 18 ])
    end

    it "keeps the worst of two throws with a disadvantage" do
      roll([ 4, 17 ], advantage: "disadvantage", advantage_sides: 20)

      expect(json_body["dice"].find { |d| d["kept"] }["value"]).to eq(4)
      expect(json_body["total"]).to eq(4)
    end

    it "applies the advantage to a d6 of a 1d20 + 1d6 roll: the d20 is thrown once, the d6 twice" do
      roll([ 12, 2, 5 ], composition: [ group(20, 1), group(6, 1) ], advantage: "advantage", advantage_sides: 6)

      expect(response).to have_http_status(:created)
      expect(json_body["dice"].count { |d| d["sides"] == 20 }).to eq(1)
      expect(json_body["dice"].select { |d| d["sides"] == 6 }.map { |d| d["value"] }).to contain_exactly(2, 5)
      expect(json_body["dice"].reject { |d| d["kept"] }).to eq([ { "sides" => 6, "value" => 2, "kept" => false } ])
      expect(json_body["total"]).to eq(17)
      expect(json_body["critical"]).to be_nil
    end

    it "throws only one extra die, whatever the number of dice of the chosen type" do
      rng = script_dice(1, 2, 3, 6)

      post_roll(roll_path(party), virtual_body(composition: [ group(6, 3) ], advantage: "advantage", advantage_sides: 6))

      expect(response).to have_http_status(:created)
      expect(rng.draws).to eq(4)
      expect(json_body["dice"].count { |d| !d["kept"] }).to eq(1)
    end

    it "refuses an advantage on a die type that is not in the roll, nothing drawn, saved or broadcast" do
      expect_no_draw

      post_roll(roll_path(party), virtual_body(composition: [ group(20, 1) ], advantage: "advantage", advantage_sides: 6))

      expect(response).to have_http_status(:unprocessable_content)
      expect_french_error_messages
      expect(DiceRoll.count).to eq(0)
      expect(all_broadcasts).to be_empty
    end

    it "refuses an advantage without a die type, nothing drawn or saved" do
      expect_no_draw

      post_roll(roll_path(party), virtual_body(advantage: "advantage", advantage_sides: nil))

      expect(response).to have_http_status(:unprocessable_content)
      expect(DiceRoll.count).to eq(0)
    end

    it "refuses an unknown advantage value and an unsupported die type, nothing drawn or saved" do
      expect_no_draw

      post_roll(roll_path(party), virtual_body(advantage: "double"))
      expect(response).to have_http_status(:unprocessable_content)

      post_roll(roll_path(party), virtual_body(composition: [ group(7, 1) ]))
      expect(response).to have_http_status(:unprocessable_content)
      expect(DiceRoll.count).to eq(0)
    end
  end
end
