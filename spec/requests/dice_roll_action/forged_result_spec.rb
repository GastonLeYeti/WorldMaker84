require "rails_helper"
require "json"

# Acceptance (Trello S2EBNm0Q), criterion 3: the result of a virtual roll never
# comes from the client.
RSpec.describe "Virtual roll result", :dice_roll_action, type: :request do
  include AccountsHelpers

  let(:party) { create(:party, :ready) }
  let!(:player) { player_of_party(party) }

  around { |example| with_forgery_protection { example.run } }

  before { sign_in_through_form(player) }

  forged = {
    "result" => 20,
    "total" => 999,
    "dice" => [ { "sides" => 20, "value" => 20, "kept" => true } ],
    "mode" => "physical",
    "critical" => "success"
  }

  it "ignores the forged result fields and saves only what the engine drew" do
    script_dice(5)

    post_roll(roll_path(party), virtual_body(modifier: 2).merge(forged))

    expect(response).to have_http_status(:created)
    roll = DiceRoll.last
    expect(roll.mode).to eq("virtual")
    expect(roll.dice).to eq([ { "sides" => 20, "value" => 5, "kept" => true } ])
    expect(roll.total).to eq(7)
  end

  it "answers and broadcasts the engine result, not the forged one" do
    script_dice(5)

    post_roll(roll_path(party), virtual_body(modifier: 2).merge(forged))

    expect(json_body.values_at("total", "critical")).to eq([ 7, nil ])
    expect(roll_events(table_stream_of(party)).first.values_at("total", "critical")).to eq([ 7, nil ])
  end

  it "draws from the engine for a given roll: the scripted source is consulted exactly once for 1d20" do
    rng = script_dice(5)

    post_roll(roll_path(party), virtual_body.merge(forged))

    expect(rng.draws).to eq(1)
  end
end
