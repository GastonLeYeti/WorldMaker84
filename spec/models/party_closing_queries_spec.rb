require "rails_helper"

# Acceptance (ticket "Fermer une partie (MJ uniquement)"), criteria 8 to 10:
# a closed party no longer counts as active; the archives and the current
# parties of an account are told apart. The contract (Party.active_led_by,
# Party.archived_for, Party.in_progress_for) is in
# spec/support/party_closing_helpers.rb.
RSpec.describe "Closed parties: reads on the parties of an account", type: :model do
  include PartyClosingHelpers

  let(:account) { create(:user) }

  def lead(party) = create(:party_membership, :game_master, party: party, user: account)

  def play(party) = create(:party_membership, :player, party: party, user: account)

  def closed_party(name = nil) = create(:party, :ready, **{ name: name }.compact).tap { |party| close_directly(party) }

  it "starts every party open" do
    expect(create(:party, :ready).closed?).to be(false)
    expect(Party.columns_hash.fetch("closed_at").null).to be(true)
  end

  describe "active parties led by an account" do
    it "returns only the open party it leads, neither the closed one it leads nor the one where it is only a player" do
      closed = closed_party.tap { |party| lead(party) }
      open_led = create(:party, :ready).tap { |party| lead(party) }
      played = create(:party, :ready).tap { |party| play(party) }

      result = Party.active_led_by(account).to_a

      expect(result).to contain_exactly(open_led)
      expect(result).not_to include(closed, played)
    end

    it "is empty when every party the account leads is closed" do
      2.times { lead(closed_party) }

      expect(Party.active_led_by(account).to_a).to be_empty
    end

    it "is empty for an account that leads nothing" do
      expect(Party.active_led_by(create(:user)).to_a).to be_empty
    end
  end

  describe "archives and current parties of an account" do
    it "puts the closed parties it belongs to in the archives and the open ones in progress, never a party it is not a member of" do
      archived = closed_party.tap { |party| play(party) }
      current = create(:party, :ready).tap { |party| play(party) }
      stranger_archive = closed_party

      expect(Party.archived_for(account).to_a).to contain_exactly(archived)
      expect(Party.in_progress_for(account).to_a).to contain_exactly(current)
      expect(Party.archived_for(account).to_a).not_to include(stranger_archive)
    end

    it "lists the closed party in the archives of the game master as well as of the players" do
      party = closed_party
      lead(party)
      player = player_of(party)

      expect(Party.archived_for(account).to_a).to contain_exactly(party)
      expect(Party.archived_for(player).to_a).to contain_exactly(party)
      expect(Party.in_progress_for(account).to_a).to be_empty
    end

    it "keeps a party still generating or failed among the current parties, not the archives" do
      generating = create(:party, :generating).tap { |party| lead(party) }
      failed = create(:party, :failed).tap { |party| lead(party) }

      expect(Party.in_progress_for(account).to_a).to contain_exactly(generating, failed)
      expect(Party.archived_for(account).to_a).to be_empty
    end

    it "is empty for an account that belongs to no party" do
      closed_party

      expect(Party.archived_for(create(:user)).to_a).to be_empty
      expect(Party.in_progress_for(create(:user)).to_a).to be_empty
    end
  end
end
