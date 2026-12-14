require "rails_helper"

# Acceptance (Trello gcgAZVzP, criteria 2 and 4): a roll without author, without
# party or with a mode other than virtual / physical is refused by validation
# (and by the database); the timestamp is stored in UTC; a recorded roll cannot
# be modified or deleted. Contract: spec/factories/dice_rolls.rb.
RSpec.describe "DiceRoll (data model)", type: :dice_roll_model do
  let!(:party_and_gm) { party_with_gm }
  let(:party) { party_and_gm.first }
  let(:gm) { party_and_gm.last }
  let(:player) { add_player(party) }

  def attrs(**overrides) = roll_attributes(party: party, user: player, **overrides)

  describe "a valid roll written then read back" do
    it "keeps its party, author, mode, composition, modifier, dice and total" do
      roll = DiceRoll.create!(attrs(modifier: 3, total: 17))

      reloaded = DiceRoll.find(roll.id)
      expect([ reloaded.party_id, reloaded.user_id, reloaded.mode, reloaded.composition, reloaded.modifier, reloaded.dice, reloaded.total ])
        .to eq([ party.id, player.id, "virtual", [ group(20, 1) ], 3, [ die(20, 14) ], 17 ])
    end

    it "records a physical roll in the same history as a virtual one" do
      DiceRoll.create!(attrs)
      DiceRoll.create!(attrs(mode: "physical", dice: [ die(20, 9) ], total: 9))

      expect(DiceRoll.where(party_id: party.id).pluck(:mode)).to contain_exactly("virtual", "physical")
    end

    it "is built by the reusable factory, author member of the party" do
      roll = create(:dice_roll)

      expect(roll).to be_persisted
      expect(PartyMembership.exists?(party_id: roll.party_id, user_id: roll.user_id)).to be(true)
      expect(create(:dice_roll, :physical).mode).to eq("physical")
    end
  end

  describe "criterion 4: a roll without author, without party or with another mode is refused by validation" do
    it "refuses a roll without author and writes nothing" do
      expect(refused_without_writing?(attrs(user: nil))).to be(true)
    end

    it "refuses a roll without party and writes nothing" do
      expect(refused_without_writing?(attrs(party: nil))).to be(true)
    end

    %w[magic online].push("", nil).each do |mode|
      it "refuses the mode #{mode.inspect} and writes nothing" do
        expect(refused_without_writing?(attrs(mode: mode))).to be(true)
      end
    end

    it "accepts virtual and physical (control for the refusals)" do
      expect(accepted?(attrs(mode: "virtual"))).to be(true)
      expect(accepted?(attrs(mode: "physical"))).to be(true)
    end
  end

  describe "criterion 4: the database refuses what validation refuses (direct insertion)" do
    def row(**overrides)
      { party_id: party.id, user_id: player.id, mode: "virtual", composition: [ group(20, 1) ], modifier: 0,
        advantage: "none", dice: [ die(20, 14) ], total: 14 }.merge(overrides)
    end

    it "accepts a complete row (control)" do
      expect { DiceRoll.insert!(row) }.to change(DiceRoll, :count).by(1)
    end

    it "refuses a row without author with a NOT NULL violation" do
      expect { DiceRoll.transaction(requires_new: true) { DiceRoll.insert!(row(user_id: nil)) } }
        .to raise_error(ActiveRecord::NotNullViolation)
      expect(DiceRoll.count).to eq(0)
    end

    it "refuses a row without party with a NOT NULL violation" do
      expect { DiceRoll.transaction(requires_new: true) { DiceRoll.insert!(row(party_id: nil)) } }
        .to raise_error(ActiveRecord::NotNullViolation)
    end

    it "refuses a row without mode with a NOT NULL violation" do
      expect { DiceRoll.transaction(requires_new: true) { DiceRoll.insert!(row(mode: nil)) } }
        .to raise_error(ActiveRecord::NotNullViolation)
    end

    it "refuses a mode other than virtual / physical with a constraint violation" do
      expect { DiceRoll.transaction(requires_new: true) { DiceRoll.insert!(row(mode: "magic")) } }
        .to raise_error(ActiveRecord::StatementInvalid)
      expect(DiceRoll.count).to eq(0)
    end

    it "refuses a row pointing at a party that does not exist" do
      expect { DiceRoll.transaction(requires_new: true) { DiceRoll.insert!(row(party_id: 0)) } }
        .to raise_error(ActiveRecord::InvalidForeignKey)
    end
  end

  describe "criterion 4: the timestamp is stored in UTC" do
    it "writes created_at as the UTC instant, whatever the application zone" do
      Time.use_zone("Asia/Tokyo") do
        travel_to(Time.utc(2026, 12, 14, 21, 30, 0)) { DiceRoll.create!(attrs) }
      end
      roll = DiceRoll.last
      raw = DiceRoll.connection.select_value("SELECT to_char(created_at, 'YYYY-MM-DD HH24:MI:SS') FROM dice_rolls WHERE id = #{roll.id}")

      expect(raw).to eq("2026-12-14 21:30:00")
      expect(roll.created_at.utc).to eq(Time.utc(2026, 12, 14, 21, 30, 0))
    end
  end

  describe "criterion 2: a recorded roll cannot be modified or deleted (append-only)" do
    let!(:roll) { DiceRoll.create!(attrs(modifier: 2, total: 16)) }

    def attempt
      yield
    rescue ActiveRecord::ReadOnlyRecord, ActiveRecord::RecordNotDestroyed, ActiveRecord::RecordNotSaved, ActiveRecord::RecordInvalid
      false
    end

    it "does not change a field of a persisted roll" do
      attempt { roll.update(modifier: 9, total: 23) }
      attempt { DiceRoll.find(roll.id).update!(total: 99) }

      expect(DiceRoll.find(roll.id).attributes.values_at("modifier", "total")).to eq([ 2, 16 ])
    end

    it "does not delete a persisted roll" do
      attempt { roll.destroy }
      attempt { DiceRoll.find(roll.id).destroy! }

      expect(DiceRoll.exists?(roll.id)).to be(true)
    end

    it "marks a persisted roll as read-only" do
      expect(DiceRoll.find(roll.id)).to be_readonly
    end
  end
end
