require "rails_helper"

# Acceptance (ticket "Annuler une partie en cours de génération"), criteria 4
# to 7: only a party "en génération" can be cancelled; the cancellation removes
# the party and its memberships and nothing else; the party is a plain 404
# afterwards and in no list; a generation job that runs later does nothing.
# The contract is at the top of spec/support/party_cancel_helpers.rb.
RSpec.describe "Cancelling a party: what happens", type: :request do
  include AccountsHelpers
  include ActiveJob::TestHelper
  include PartyMembershipHelpers
  include PartyGenerationJobHelpers
  include PartyCancelHelpers

  around { |example| with_forgery_protection { with_test_queue_adapter { example.run } } }

  describe "only a party « en génération » (forged requests, valid token)" do
    it "refuses the cancellation of a « prête » party and of a « échec » party with the locale message, and keeps them" do
      ready = create(:party, :ready, name: "Prête")
      failed = create(:party, :failed, name: "En échec")
      game_master = create(:user)
      [ ready, failed ].each { |party| create(:party_membership, :game_master, party: party, user: game_master) }
      sign_in_through_form(game_master)
      state = stored_state

      [ ready, failed ].each do |party|
        post_cancel(party)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response_text).to include(message)
        expect(message).not_to match(/translation missing/i)
      end
      expect(stored_state).to eq(state)
    end
  end

  describe "a successful cancellation" do
    let(:party) { create(:party, :generating, name: "Table annulée") }
    let!(:game_master) { gm_of(party) }
    let!(:player) { player_of(party) }
    let(:other_party) { create(:party, :ready, name: "Table Q").tap { |q| create(:party_membership, :game_master, party: q, user: game_master) } }
    let!(:untouched) { other_party }

    before { sign_in_through_form(game_master) }

    it "removes the party and all its memberships from the database, with no archive and no flag left" do
      post_cancel(party)

      expect(response.status).to be_between(200, 399)
      expect(party_exists?(party)).to be(false)
      expect(memberships_of(party)).to be_empty
      expect(PartyMembership.where(party_id: party.id).count).to eq(0)
      expect(Party.column_names).not_to include("cancelled_at", "deleted_at", "archived_at")
    end

    it "leaves the accounts and the other party (with its memberships) strictly unchanged" do
      accounts = User.order(:id).map(&:attributes)
      other_party_state = [ Party.find(other_party.id).attributes, memberships_of(other_party).order(:id).map(&:attributes) ]

      post_cancel(party)

      expect(User.order(:id).map(&:attributes)).to eq(accounts)
      expect(User.where(id: [ game_master.id, player.id ]).count).to eq(2)
      expect([ Party.find(other_party.id).attributes, memberships_of(other_party).order(:id).map(&:attributes) ]).to eq(other_party_state)
    end

    it "answers 404 like an unknown party when the cancellation is sent again" do
      post_cancel(party)
      post_cancel(party)

      expect(response).to have_http_status(:not_found)
    end

    it "removes the party from the lists visible to the game master and to the player (PartyPolicy scope)" do
      post_cancel(party)

      expect(PartyPolicy::Scope.new(game_master, Party).resolve.pluck(:id)).to eq([ other_party.id ])
      expect(PartyPolicy::Scope.new(player, Party).resolve).to be_empty
      expect(Party.where(name: "Table annulée")).to be_empty
    end

    it "is not reachable any more by the player: the player tab of the cancelled party is a 404" do
      post_cancel(party)
      delete "/users/sign_out"
      sign_in_through_form(player)

      get TabRegistry.find(:party, :player).path_for(party)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "a generation job already in the queue" do
    it "ends without error once the party is cancelled: nothing created or recreated, nobody notified" do
      party = create(:party, :generating)
      game_master = gm_of(party)
      player_of(party)
      PartyGeneration.launch(party)
      sign_in_through_form(game_master)
      post_cancel(party)
      counts = row_counts
      allow(PartyGeneration).to receive(:generate)

      expect { perform_enqueued_jobs }.not_to raise_error

      expect(PartyGeneration).not_to have_received(:generate)
      expect(row_counts).to eq(counts)
      expect(party_exists?(party)).to be(false)
      expect(broadcasts_to(game_master)).to be_empty
    end
  end
end
