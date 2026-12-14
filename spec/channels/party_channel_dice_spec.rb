require "rails_helper"

# Acceptance (Trello S2EBNm0Q), criterion 6: a client subscribed to the party
# channel cannot make a roll through it; the roll only exists through the
# HTTP action protected by CSRF.
RSpec.describe "Party channel and dice rolls", :party_channel, :dice_roll_action, type: :channel do
  let!(:table) { table_of_three }
  let(:party) { table[0] }

  before { self.class.tests PartyChannel }

  forged = {
    "roll" => { "composition" => [ { "sides" => 20, "count" => 1 } ], "modifier" => 0 },
    "roll_dice" => { "composition" => [ { "sides" => 20, "count" => 1 } ] },
    "dice_roll" => { "composition" => [ { "sides" => 20, "count" => 1 } ] },
    "create_dice_roll" => { "dice" => [ { "sides" => 20, "value" => 20, "kept" => true } ], "total" => 20 },
    "physical_roll" => { "dice" => [ { "sides" => 20, "value" => 20 } ] }
  }

  { "game master" => 1, "player" => 2 }.each do |role, index|
    forged.each do |action, data|
      it "executes nothing when the #{role} performs '#{action}': no roll saved, nothing broadcast" do
        subscribe_as(table[index], party.id)
        before_broadcasts = broadcasts_count

        begin
          perform(action, data)
        rescue StandardError
          nil
        end

        expect(DiceRoll.count).to eq(0)
        expect(broadcasts_count).to eq(before_broadcasts)
      end
    end
  end

  it "stays receive-only: no action method, so a roll cannot be requested through the socket" do
    expect(PartyChannel.action_methods.to_a - %w[subscribed unsubscribed]).to be_empty
  end
end
