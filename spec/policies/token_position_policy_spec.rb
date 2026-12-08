require "rails_helper"

# Acceptance (Trello MSMF2kjj, criterion 1): a player of another table or a
# visitor who reads or modifies a pawn, through the scope or a forged
# identifier, is refused or gets a 404, and no position is revealed. The game
# master reads and writes every pawn of his table; a player of the table reads
# them only once the map is published (Trello lIJwq10p). Contract:
# spec/factories/token_positions.rb.
RSpec.describe "TokenPositionPolicy", type: :map_model do
  let!(:party_x_and_gm) { party_with_gm }
  let(:party_x) { party_x_and_gm.first }
  let(:gm_of_x) { party_x_and_gm.last }
  let!(:map_x) { create(:map_state, party: party_x) }
  let!(:pawn_x) { create(:token_position, map_state: map_x, x: 1, y: 1) }
  let(:owner_of_pawn) { pawn_x.character.user }
  let(:player_of_x) { add_player(party_x) }

  let!(:party_y_and_gm) { party_with_gm }
  let(:party_y) { party_y_and_gm.first }
  let(:gm_of_y) { party_y_and_gm.last }
  let(:player_of_y) { add_player(party_y) }
  let!(:map_y) { create(:map_state, party: party_y) }
  let!(:pawn_y) { create(:token_position, map_state: map_y, x: 2, y: 2) }
  let(:stranger) { create(:user) }

  PAWN_RIGHTS = %i[show? create? update? destroy?].freeze
  PAWN_DENIED = PAWN_RIGHTS.index_with(false).freeze

  def policy(user, token = pawn_x) = TokenPositionPolicy.new(user, token)
  def rights(user) = PAWN_RIGHTS.index_with { |right| policy(user).public_send(right) }
  def scope_for(user) = TokenPositionPolicy::Scope.new(user, TokenPosition).resolve

  it "is the policy Pundit resolves for a TokenPosition" do
    expect(Pundit.policy!(gm_of_x, pawn_x)).to be_a(TokenPositionPolicy)
  end

  describe "the game master of the table" do
    it "may read and write the pawns of his table" do
      expect(rights(gm_of_x)).to eq(show?: true, create?: true, update?: true, destroy?: true)
    end

    it "finds the pawns of his table, and only them, in his scope" do
      expect(scope_for(gm_of_x).to_a).to eq([ pawn_x ])
    end

    it "may not write the pawns of another table" do
      expect(policy(gm_of_x, pawn_y).update?).to be(false)
      expect(policy(gm_of_x, pawn_y).show?).to be(false)
    end
  end

  {
    "a player of the table" => :player_of_x,
    "the player who owns the pawn" => :owner_of_pawn
  }.each do |label, who|
    describe label do
      it "may not read the pawns of his table while the map is unpublished, nor create or destroy them " \
         "(Trello lIJwq10p: no pawn for a player before publication)" do
        expect(rights(send(who))).to eq(PAWN_DENIED)
      end

      it "may read the pawns of his table once the map is published, but not create or destroy them" do
        map_x.update_columns(published_at: Time.utc(2026, 11, 21, 15, 0, 0))
        rights = rights(send(who))

        expect(rights).to include(show?: true, create?: false, destroy?: false)
      end

      it "finds the pawns of his table, and none of another table, in his scope" do
        user = send(who)

        expect(scope_for(user).to_a).to eq([ pawn_x ])
        expect { scope_for(user).find(pawn_y.id) }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end

  {
    "the game master of another table" => :gm_of_y,
    "a player of another table" => :player_of_y,
    "an account with no membership" => :stranger
  }.each do |label, who|
    describe "criterion 1: #{label}" do
      it "is denied show?, create?, update? and destroy? on the pawn" do
        expect(rights(send(who))).to eq(PAWN_DENIED)
      end

      it "does not list the pawn in its scope, and a forged identifier resolves to nothing (404)" do
        user = send(who)

        expect(scope_for(user).to_a).not_to include(pawn_x)
        expect { scope_for(user).find(pawn_x.id) }.to raise_error(ActiveRecord::RecordNotFound)
        expect(scope_for(user).where(map_state_id: map_x.id).pluck(:x, :y)).to be_empty
      end
    end
  end

  describe "criterion 1: a visitor (no signed-in user)" do
    it "has an empty scope, without raising" do
      expect { scope_for(nil) }.not_to raise_error
      expect(scope_for(nil).to_a).to be_empty
    end

    PAWN_RIGHTS.each do |right|
      it "is denied #{right}, without raising" do
        expect(policy(nil).public_send(right)).to be(false)
      end
    end
  end

  describe "the role is read from the membership, never from the pawn or the account" do
    it "refuses a former game master once the membership is gone" do
      PartyMembership.where(party_id: party_x.id, user_id: gm_of_x.id).delete_all

      expect(rights(gm_of_x)).to eq(PAWN_DENIED)
      expect(scope_for(gm_of_x).to_a).to be_empty
    end

    it "refuses a former player once the membership is gone, even as owner of the pawn" do
      PartyMembership.where(party_id: party_x.id, user_id: owner_of_pawn.id).delete_all

      expect(rights(owner_of_pawn)).to eq(PAWN_DENIED)
      expect(scope_for(owner_of_pawn).to_a).to be_empty
    end
  end
end
