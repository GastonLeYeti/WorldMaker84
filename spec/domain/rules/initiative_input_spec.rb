require "rails_helper"

# Input guards of Rules::Initiative: a malformed request is rejected before any
# die is drawn, like every roll of the rules engine.
RSpec.describe Rules::Initiative do
  let(:valid) { { id: "ana", dexterity: 14, dexterity_modifier: 2 } }

  # Rolls with a scripted source and returns it, so draws can be checked.
  def expect_rejected(participants, message)
    rng = ScriptedRng.new(10, 10)
    expect { described_class.roll(participants: participants, rng: rng) }
      .to raise_error(ArgumentError, message)
    expect(rng.draws).to eq(0)
  end

  it "rejects participants that are not an Array" do
    expect_rejected(valid, /participants must be an Array/)
  end

  it "rejects a participant missing a key" do
    expect_rejected([ valid.except(:dexterity) ], /participant must be a Hash/)
  end

  it "rejects a non-Integer Dexterity score" do
    expect_rejected([ valid.merge(dexterity: "14") ], /dexterity must be an Integer/)
  end

  it "rejects a non-Integer Dexterity modifier, even after a valid participant" do
    expect_rejected([ valid, valid.merge(id: "bo", dexterity_modifier: 2.0) ], /modifier must be an Integer/)
  end

  it "rejects duplicate participant ids" do
    expect_rejected([ valid, valid ], /participant ids must be unique/)
  end

  it "rejects a random source without #rand" do
    expect { described_class.roll(participants: [ valid ], rng: Object.new) }
      .to raise_error(ArgumentError, /rng must answer #rand/)
  end

  it "returns frozen tie lists so a caller cannot alter a result" do
    result = described_class.roll(participants: [ valid ], rng: ScriptedRng.new(10))

    expect(result.first.tied_with).to be_frozen
  end
end
