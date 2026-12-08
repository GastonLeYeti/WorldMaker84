require "rails_helper"

# Acceptance (ticket "Modèle de carte"): only the game master of the party reads
# or writes its map; a player, a stranger and a visitor get nothing (a player's
# view of the map goes through a projection, another ticket). Contract:
# spec/support/map_state_helpers.rb.
RSpec.describe "MapStatePolicy", type: :map_model do
  let!(:party_x_and_gm) { party_with_gm }
  let(:party_x) { party_x_and_gm.first }
  let(:gm_of_x) { party_x_and_gm.last }
  let!(:map_x) { create(:map_state, party: party_x) }
  let(:player_of_x) { add_player(party_x) }
  let(:party_y_and_gm) { party_with_gm }
  let(:gm_of_y) { party_y_and_gm.last }
  let(:player_of_y) { add_player(party_y_and_gm.first) }
  let(:stranger) { create(:user) }

  MAP_RIGHTS = %i[show? create? update? destroy?].freeze

  def policy(user) = MapStatePolicy.new(user, map_x)
  def rights(user) = MAP_RIGHTS.index_with { |right| policy(user).public_send(right) }
  def scope_for(user) = MapStatePolicy::Scope.new(user, MapState).resolve

  it "is the policy Pundit resolves for a MapState" do
    expect(Pundit.policy!(gm_of_x, map_x)).to be_a(MapStatePolicy)
  end

  describe "the game master of the party" do
    it "may read and write its map" do
      expect(policy(gm_of_x).show?).to be(true)
      expect(policy(gm_of_x).update?).to be(true)
      expect(policy(gm_of_x).create?).to be(true)
    end

    it "finds its map in its scope" do
      expect(scope_for(gm_of_x).to_a).to eq([ map_x ])
    end
  end

  {
    "a player of the party" => :player_of_x,
    "the game master of another party" => :gm_of_y,
    "a player of another party" => :player_of_y,
    "an account with no membership" => :stranger
  }.each do |label, who|
    describe label do
      it "is denied show?, create?, update? and destroy? on the map" do
        expect(rights(send(who))).to eq(show?: false, create?: false, update?: false, destroy?: false)
      end

      it "does not list the map in its scope, and a forged identifier resolves to nothing (404)" do
        user = send(who)

        expect(scope_for(user).to_a).not_to include(map_x)
        expect { scope_for(user).find(map_x.id) }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end

  describe "a visitor (no signed-in user)" do
    it "has an empty scope, without raising" do
      expect { scope_for(nil) }.not_to raise_error
      expect(scope_for(nil).to_a).to be_empty
    end

    MAP_RIGHTS.each do |right|
      it "is denied #{right}, without raising" do
        expect(policy(nil).public_send(right)).to be(false)
      end
    end
  end

  describe "the role is read from the membership, never from the map or the account" do
    it "refuses a former member once the membership is gone" do
      PartyMembership.where(party_id: party_x.id, user_id: gm_of_x.id).delete_all

      expect(rights(gm_of_x)).to eq(show?: false, create?: false, update?: false, destroy?: false)
      expect(scope_for(gm_of_x).to_a).to be_empty
    end
  end

  it "keeps the existing party scope untouched: the map is not reachable through PartyPolicy rights" do
    expect(PartyPolicy::Scope.new(player_of_x, Party).resolve.to_a).to eq([ party_x ])
    expect(scope_for(player_of_x).to_a).to be_empty
  end
end
