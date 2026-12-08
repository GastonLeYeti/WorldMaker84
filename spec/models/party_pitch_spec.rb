require "rails_helper"

# Acceptance (ticket "Pitch d'une partie"): the pitch is a free text column of
# the party, independent from the structural reference of the universe and
# distinct from the Bible. Contract: spec/support/party_pitch_helpers.rb.
RSpec.describe "Party pitch (data)", type: :model do
  include PartyPitchHelpers

  it "is a nullable text column of parties" do
    column = Party.columns_hash["pitch"]

    expect(column).not_to be_nil
    expect(column.type).to eq(:text)
    expect(column.null).to be(true)
  end

  it "is a column of its own, not the status nor the Bible" do
    expect(Party.column_names).to include("pitch")
    expect(Party.statuses.keys).not_to include("pitch")
  end

  it "keeps a long text without truncation (several thousand characters)" do
    text = "Chapitre. " * 400
    party = create(:party)
    set_pitch(party, text)

    expect(pitch_of(party)).to eq(text)
  end

  it "is never part of the generation status transitions: updating it leaves status untouched" do
    party = create(:party, :failed)
    status = party.status

    party.update!(pitch: "Un nouveau pitch")

    expect(party.reload.status).to eq(status)
  end
end
