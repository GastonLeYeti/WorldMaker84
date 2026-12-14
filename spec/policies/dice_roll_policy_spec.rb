require "rails_helper"

# Acceptance (Trello gcgAZVzP, criteria 1, 2 and 3): the history of a table is
# readable by every member of that table only (matrix: visitor, stranger,
# game master or player of another table, player, game master, author), in
# chronological order, and nobody can modify or delete a roll. Contract:
# spec/factories/dice_rolls.rb.
RSpec.describe "DiceRollPolicy", type: :dice_roll_model do
  let!(:party_x_and_gm) { party_with_gm }
  let(:party_x) { party_x_and_gm.first }
  let(:gm_of_x) { party_x_and_gm.last }
  let(:player_a) { add_player(party_x) }
  let(:player_b) { add_player(party_x) }

  let!(:party_y_and_gm) { party_with_gm }
  let(:party_y) { party_y_and_gm.first }
  let(:gm_of_y) { party_y_and_gm.last }
  let(:player_of_y) { add_player(party_y) }
  let(:stranger) { create(:user) }

  let!(:roll_x) { create(:dice_roll, party: party_x, user: player_a) }
  let!(:roll_y) { create(:dice_roll, party: party_y, user: player_of_y) }

  def policy(user, record = roll_x) = DiceRollPolicy.new(user, record)
  def scope_for(user) = DiceRollPolicy::Scope.new(user, DiceRoll).resolve

  it "is the policy Pundit resolves for a DiceRoll" do
    expect(Pundit.policy!(gm_of_x, roll_x)).to be_a(DiceRollPolicy)
  end

  describe "criterion 3: every member of the table reads the history" do
    { "the game master" => :gm_of_x, "the author" => :player_a, "another player of the table" => :player_b }.each do |label, who|
      describe label do
        it "may read a roll of his table" do
          expect(policy(send(who)).show?).to be(true)
        end

        it "finds the rolls of his table, and none of another table, in his scope" do
          user = send(who)

          expect(scope_for(user).to_a).to eq([ roll_x ])
          expect { scope_for(user).find(roll_y.id) }.to raise_error(ActiveRecord::RecordNotFound)
        end
      end
    end

    it "shows the game master and two players the same rolls, virtual and physical, in chronological order" do
      DiceRoll.delete_all
      first = travel_to(Time.utc(2026, 12, 14, 18, 0, 0)) { create(:dice_roll, party: party_x, user: player_a) }
      third = travel_to(Time.utc(2026, 12, 14, 20, 0, 0)) { create(:dice_roll, :physical, party: party_x, user: gm_of_x) }
      second = travel_to(Time.utc(2026, 12, 14, 19, 0, 0)) { create(:dice_roll, :physical, party: party_x, user: player_b) }

      [ gm_of_x, player_a, player_b ].each do |user|
        history = scope_for(user).chronological.to_a
        expect(history).to eq([ first, second, third ])
        expect(history.map(&:mode)).to eq(%w[virtual physical physical])
      end
    end
  end

  {
    "the game master of another table" => :gm_of_y,
    "a player of another table" => :player_of_y,
    "an account with no membership" => :stranger
  }.each do |label, who|
    describe "criterion 1: #{label}" do
      it "is denied show? on the roll" do
        expect(policy(send(who)).show?).to be(false)
      end

      it "does not list the roll in its scope, and a forged identifier resolves to nothing (404)" do
        user = send(who)

        expect(scope_for(user).to_a).not_to include(roll_x)
        expect { scope_for(user).find(roll_x.id) }.to raise_error(ActiveRecord::RecordNotFound)
        expect(scope_for(user).where(party_id: party_x.id)).to be_empty
      end
    end
  end

  describe "criterion 1: a visitor (no signed-in user)" do
    it "has an empty scope, without raising" do
      expect { scope_for(nil) }.not_to raise_error
      expect(scope_for(nil).to_a).to be_empty
    end

    it "is denied show?, update? and destroy?, without raising" do
      expect([ policy(nil).show?, policy(nil).update?, policy(nil).destroy? ]).to eq([ false, false, false ])
    end
  end

  describe "criterion 2: nobody modifies or deletes a roll (append-only)" do
    { "the game master" => :gm_of_x, "the author" => :player_a, "another player of the table" => :player_b,
      "the game master of another table" => :gm_of_y, "a stranger" => :stranger }.each do |label, who|
      it "denies update? and destroy? to #{label}" do
        expect([ policy(send(who)).update?, policy(send(who)).edit?, policy(send(who)).destroy? ]).to eq([ false, false, false ])
      end
    end
  end

  describe "the role is read from the membership, never from the roll or the account" do
    it "refuses a former game master once the membership is gone" do
      PartyMembership.where(party_id: party_x.id, user_id: gm_of_x.id).delete_all

      expect(policy(gm_of_x).show?).to be(false)
      expect(scope_for(gm_of_x).to_a).to be_empty
    end

    it "refuses the author of a roll once he left the table" do
      PartyMembership.where(party_id: party_x.id, user_id: player_a.id).delete_all

      expect(policy(player_a).show?).to be(false)
      expect(scope_for(player_a).to_a).to be_empty
    end
  end
end
