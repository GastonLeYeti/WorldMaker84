require "rails_helper"
require "json"

# Acceptance (ticket "Publication du Pitch par le MJ"), criterion 1, channel
# side: as long as the pitch is not published, nothing of it reaches a player
# through the party channel. Contract at the top of
# spec/support/pitch_publication_helpers.rb.
RSpec.describe "Party channel and an unpublished pitch", :party_channel, type: :channel do
  let!(:table) { table_of_three }
  let(:party) { table[0] }
  let(:player) { table[2] }

  before do
    self.class.tests PartyChannel
    Party.where(id: party.id).update_all(pitch: "Une brume recouvre la vallée des rois")
  end

  it "transmits nothing of the unpublished pitch to a player of the table, and the party is unpublished" do
    subscribe_as(player, party.id)

    expect(Party.find(party.id).pitch_published?).to be(false)
    expect(JSON.generate(received_messages)).not_to include("brume")
  end
end
