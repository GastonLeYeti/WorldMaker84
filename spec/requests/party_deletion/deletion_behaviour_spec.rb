require "rails_helper"

# Acceptance (ticket "Supprimer une partie en échec"), criteria 4 to 7: only a
# party « échec » can be deleted; the deletion removes the party and
# everything that belongs to it and nothing else; the party is a plain 404
# afterwards and in no list; a failed party is deletable whichever element
# of the generation failed. The contract is at the top of
# spec/support/party_deletion_helpers.rb.
RSpec.describe "Deleting a failed party: what happens", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyDeletionHelpers

  around { |example| with_forgery_protection { example.run } }

  describe "only a party « échec » (forged requests, valid token)" do
    it "refuses the deletion of a « prête » party and of an « en génération » party with the locale message, and keeps them" do
      ready = create(:party, :ready, name: "Prête")
      generating = create(:party, :generating, name: "En génération")
      game_master = create(:user)
      [ ready, generating ].each { |party| create(:party_membership, :game_master, party: party, user: game_master) }
      [ ready, generating ].each { |party| tv_link_of(party) }
      sign_in_through_form(game_master)
      state = stored_state

      [ ready, generating ].each do |party|
        post_delete(party)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response_text).to include(message)
        expect(message).not_to match(/translation missing/i)
      end
      expect(stored_state).to eq(state)
    end
  end

  describe "a successful deletion" do
    let(:party) { create(:party, :failed, name: "Table en échec") }
    let!(:game_master) { gm_of(party) }
    let!(:player) { player_of(party) }
    let!(:own_link) { tv_link_of(party) }
    let(:other_party) { create(:party, :ready, name: "Table Q").tap { |q| create(:party_membership, :game_master, party: q, user: game_master) } }
    let!(:untouched) { other_party }
    let!(:untouched_link) { tv_link_of(other_party) }

    before { sign_in_through_form(game_master) }

    it "removes the party and everything that belongs to it from the database, with no archive and no flag left" do
      post_delete(party)

      expect(response.status).to be_between(200, 399)
      expect(party_exists?(party)).to be(false)
      expect(memberships_of(party)).to be_empty
      expect(tv_links_of(party)).to be_empty
      expect(Party.unscoped.where(id: party.id)).to be_empty
      # closed_at is the closing of a ready party, not a soft-delete marker: it is not part of this list.
      expect(Party.column_names).not_to include("deleted_at", "archived_at", "discarded_at", "cancelled_at")
    end

    it "leaves the accounts and the other party (with its memberships and links) strictly unchanged" do
      accounts = User.order(:id).map(&:attributes)
      other_state = [ Party.find(other_party.id).attributes, memberships_of(other_party).order(:id).map(&:attributes),
                      tv_links_of(other_party).order(:id).map(&:attributes) ]

      post_delete(party)

      expect(User.order(:id).map(&:attributes)).to eq(accounts)
      expect(User.where(id: [ game_master.id, player.id ]).count).to eq(2)
      expect([ Party.find(other_party.id).attributes, memberships_of(other_party).order(:id).map(&:attributes),
               tv_links_of(other_party).order(:id).map(&:attributes) ]).to eq(other_state)
    end

    it "answers 404 like an unknown party when the deletion is sent again" do
      post_delete(party)
      post_delete(party)

      expect(response).to have_http_status(:not_found)
    end

    it "removes the party from the lists visible to the game master and to the player (PartyPolicy scope)" do
      post_delete(party)

      expect(PartyPolicy::Scope.new(game_master, Party).resolve.pluck(:id)).to eq([ other_party.id ])
      expect(PartyPolicy::Scope.new(player, Party).resolve).to be_empty
      expect(Party.where(name: "Table en échec")).to be_empty
    end

    it "is not reachable any more by the player: the player tab of the deleted party is a 404" do
      post_delete(party)
      delete "/users/sign_out"
      sign_in_through_form(player)

      get TabRegistry.find(:party, :player).path_for(party)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "whichever element of the generation failed" do
    it "accepts the deletion of two failed parties of the same game master, and removes both with their memberships" do
      game_master = create(:user)
      failed_parties = [ "Échec de la bible", "Échec d'un autre lot" ].map do |name|
        create(:party, :failed, name: name).tap do |party|
          create(:party_membership, :game_master, party: party, user: game_master)
          player_of(party)
        end
      end
      sign_in_through_form(game_master)

      failed_parties.each do |party|
        post_delete(party)

        expect(response.status).to be_between(200, 399)
      end

      failed_parties.each do |party|
        expect(party_exists?(party)).to be(false)
        expect(memberships_of(party)).to be_empty
      end
    end
  end
end
