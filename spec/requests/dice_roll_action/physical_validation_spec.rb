require "rails_helper"
require "json"

# Acceptance (Trello S2EBNm0Q), criterion 4: a physical entry whose value is
# outside the range of its die is refused by validation and never enters the
# history.
RSpec.describe "Physical dice entry validation", :dice_roll_action, type: :request do
  include AccountsHelpers

  let(:party) { create(:party, :ready) }
  let!(:player) { player_of_party(party) }

  around { |example| with_forgery_protection { example.run } }

  before { sign_in_through_form(player) }

  def submit(dice) = post_roll(physical_roll_path(party), physical_body(dice: dice))

  def expect_refused
    expect(response).to have_http_status(:unprocessable_content)
    expect_french_error_messages
    expect(DiceRoll.count).to eq(0)
    expect(all_broadcasts).to be_empty
  end

  { "a d6 at 9" => [ [ 6, 9 ] ], "a d20 at 0" => [ [ 20, 0 ] ], "a d20 at 21" => [ [ 20, 21 ] ],
    "a d6 at -1" => [ [ 6, -1 ] ], "a die of 7 sides" => [ [ 7, 3 ] ], "a d6 at 3.5" => [ [ 6, 3.5 ] ],
    "a d6 with a text value" => [ [ 6, "3" ] ],
    "a valid d20 next to a d6 at 9" => [ [ 20, 14 ], [ 6, 9 ] ] }.each do |label, dice|
    it "refuses #{label}, nothing enters the history" do
      submit(dice)

      expect_refused
    end
  end

  it "refuses an entry without any die" do
    submit([])

    expect_refused
  end

  it "refuses a non-integer modifier" do
    post_roll(physical_roll_path(party), physical_body(dice: [ [ 20, 14 ] ]).merge(modifier: "1.5"))

    expect_refused
  end

  it "accepts a d20 at 1, a d20 at 20 and a d6 at 6 (bounds included)" do
    [ [ 20, 1 ], [ 20, 20 ], [ 6, 6 ] ].each do |die|
      post_roll(physical_roll_path(party), physical_body(dice: [ die ]))

      expect(response).to have_http_status(:created)
    end
    expect(DiceRoll.count).to eq(3)
  end

  it "saves a valid physical entry as physical, with its total computed by the server" do
    post_roll(physical_roll_path(party), physical_body(dice: [ [ 20, 14 ] ], modifier: 3).merge(total: 1))

    roll = DiceRoll.last
    expect([ roll.mode, roll.composition, roll.modifier, roll.total ]).to eq([ "physical", [ group(20, 1) ], 3, 17 ])
  end
end
