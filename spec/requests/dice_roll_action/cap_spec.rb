require "rails_helper"
require "json"

# Acceptance (Trello S2EBNm0Q), criterion 1 and decision 8: at most 10 dice per
# roll, the second throw of an advantage included. Contract at the top of
# spec/support/dice_roll_action_helpers.rb.
RSpec.describe "Dice roll cap", :dice_roll_action, type: :request do
  include AccountsHelpers

  let(:party) { create(:party, :ready) }
  let!(:player) { player_of_party(party) }

  around { |example| with_forgery_protection { example.run } }

  before { sign_in_through_form(player) }

  def expect_refused_without_effect
    expect(response).to have_http_status(:unprocessable_content)
    expect_french_error_messages
    expect(DiceRoll.count).to eq(0)
    expect(all_broadcasts).to be_empty
  end

  describe "criterion 1: a roll above 10 dice is refused in 422 before any draw, and 10 dice are accepted" do
    [ 11, 10_000_000 ].each do |count|
      it "refuses a virtual roll of #{count} dice (forged request), nothing drawn, saved or broadcast" do
        expect_no_draw

        post_roll(roll_path(party), virtual_body(composition: [ group(6, count) ]))

        expect_refused_without_effect
      end
    end

    it "refuses a mixed virtual roll whose groups add up to 11 dice" do
      expect_no_draw

      post_roll(roll_path(party), virtual_body(composition: [ group(6, 6), group(20, 5) ]))

      expect_refused_without_effect
    end

    it "refuses a physical entry of 11 values, nothing saved or broadcast" do
      expect_no_draw

      post_roll(physical_roll_path(party), physical_body(dice: Array.new(11) { [ 6, 3 ] }))

      expect_refused_without_effect
    end

    it "accepts a virtual roll of exactly 10 dice" do
      script_dice(*Array.new(10, 4))

      post_roll(roll_path(party), virtual_body(composition: [ group(6, 10) ]))

      expect(response).to have_http_status(:created)
      expect(DiceRoll.last.dice.size).to eq(10)
      expect(DiceRoll.last.total).to eq(40)
    end

    it "accepts a physical entry of exactly 10 values" do
      post_roll(physical_roll_path(party), physical_body(dice: Array.new(10) { [ 6, 3 ] }))

      expect(response).to have_http_status(:created)
      expect(DiceRoll.last.total).to eq(30)
    end
  end

  describe "decision 8: the second throw of an advantage counts in the cap of 10 dice" do
    it "accepts 9 dice plus an advantage (10 dice thrown)" do
      script_dice(*Array.new(10, 3))

      post_roll(roll_path(party), virtual_body(composition: [ group(6, 9) ], advantage: "advantage", advantage_sides: 6))

      expect(response).to have_http_status(:created)
      expect(DiceRoll.last.dice.size).to eq(10)
    end

    %w[advantage disadvantage].each do |kind|
      it "refuses 10 dice plus a #{kind} in 422 without any draw" do
        expect_no_draw

        post_roll(roll_path(party), virtual_body(composition: [ group(6, 10) ], advantage: kind, advantage_sides: 6))

        expect_refused_without_effect
      end
    end
  end
end
