require "rails_helper"

# Acceptance (ticket "PartyPolicy"): parties are walled off by membership. The
# role is read from PartyMembership only (see spec/support/party_membership_helpers.rb
# for the model contract: `join`, `gm_role`, `player_role`).
RSpec.describe "PartyPolicy", type: :party_model do
  let(:party_x) { create_party("X") }
  let(:party_y) { create_party("Y") }
  let(:gm_of_x) { create_account.tap { |account| join(party_x, account, gm_role) } }
  let(:player_of_x) { create_account.tap { |account| join(party_x, account, player_role) } }
  let(:gm_of_y) { create_account.tap { |account| join(party_y, account, gm_role) } }
  let(:player_of_y) { create_account.tap { |account| join(party_y, account, player_role) } }
  let(:stranger) { create_account }

  def policy(user, party) = PartyPolicy.new(user, party)
  def scope_for(user) = PartyPolicy::Scope.new(user, Party).resolve.to_a
  def rights(user, party) = %i[show? update? destroy?].index_with { |right| policy(user, party).public_send(right) }

  before { [ party_x, party_y, gm_of_x, player_of_x, gm_of_y, player_of_y, stranger ] }

  it "is the policy Pundit resolves for a Party" do
    expect(Pundit.policy!(stranger, party_x)).to be_a(PartyPolicy)
  end

  describe "an account with no membership in the party (and game master of another one)" do
    it "does not list the party in its scope" do
      expect(scope_for(gm_of_y)).not_to include(party_x)
    end

    it "is denied show?, update? and destroy?" do
      expect(rights(gm_of_y, party_x)).to eq(show?: false, update?: false, destroy?: false)
    end

    it "is denied for a stranger without any membership either" do
      expect(rights(stranger, party_x)).to eq(show?: false, update?: false, destroy?: false)
      expect(scope_for(stranger)).to be_empty
    end
  end

  describe "no signed-in user (nil)" do
    it "has an empty scope, without raising" do
      expect { scope_for(nil) }.not_to raise_error
      expect(scope_for(nil)).to be_empty
    end

    %i[index? show? create? new? update? edit? destroy?].each do |right|
      it "is denied #{right} on an existing party, without raising" do
        expect(policy(nil, party_x).public_send(right)).to be(false)
      end
    end
  end

  describe "a player of the party" do
    it "is granted show?" do
      expect(policy(player_of_x, party_x).show?).to be(true)
    end

    it "is denied update? and destroy?" do
      expect(policy(player_of_x, party_x).update?).to be(false)
      expect(policy(player_of_x, party_x).destroy?).to be(false)
    end

    it "is denied edit? as well" do
      expect(policy(player_of_x, party_x).edit?).to be(false)
    end

    it "lists the party in its scope" do
      expect(scope_for(player_of_x)).to include(party_x)
    end
  end

  describe "the game master of the party" do
    it "is granted show?, update? and destroy?" do
      expect(rights(gm_of_x, party_x)).to eq(show?: true, update?: true, destroy?: true)
    end

    it "lists the party in its scope" do
      expect(scope_for(gm_of_x)).to include(party_x)
    end

    it "is denied update? and destroy? on the party of another table" do
      expect(rights(gm_of_x, party_y)).to eq(show?: false, update?: false, destroy?: false)
    end
  end

  describe "a player of the other table (member of Y, not of X)" do
    it "does not see X in its scope" do
      expect(scope_for(player_of_y)).to eq([ party_y ])
    end

    it "is denied every right on X" do
      expect(rights(player_of_y, party_x)).to eq(show?: false, update?: false, destroy?: false)
      expect(policy(player_of_y, party_x).edit?).to be(false)
    end
  end

  describe "an account that is game master of A, player of B and unrelated to C" do
    let(:party_a) { create_party("A") }
    let(:party_b) { create_party("B") }
    let(:party_c) { create_party("C") }
    let(:account) { create_account }

    before do
      join(party_a, account, gm_role)
      join(party_b, account, player_role)
      party_c
    end

    it "has a scope that contains exactly A and B" do
      expect(scope_for(account)).to contain_exactly(party_a, party_b)
    end

    it "is granted show?, update? and destroy? on A" do
      expect(rights(account, party_a)).to eq(show?: true, update?: true, destroy?: true)
    end

    it "is granted show? only on B" do
      expect(rights(account, party_b)).to eq(show?: true, update?: false, destroy?: false)
    end

    it "is denied everything on C" do
      expect(rights(account, party_c)).to eq(show?: false, update?: false, destroy?: false)
    end
  end

  describe "a player whose membership has been removed" do
    before { PartyMembership.where(party: party_x, user: player_of_x).delete_all }

    it "no longer sees the party in its scope" do
      expect(scope_for(player_of_x)).not_to include(party_x)
    end

    it "is denied show?" do
      expect(policy(player_of_x, party_x).show?).to be(false)
    end
  end

  describe "create? and index?" do
    it "are granted to any signed-in user, even without membership" do
      expect(policy(stranger, Party.new).create?).to be(true)
      expect(policy(stranger, Party).index?).to be(true)
    end

    it "keep the listing filtered by the scope for a signed-in user" do
      expect(scope_for(stranger)).to be_empty
    end
  end

  describe "the role is read from PartyMembership only" do
    it "does not grant anything to an account because of attributes of the account itself" do
      expect(rights(stranger, party_x)).to eq(show?: false, update?: false, destroy?: false)
      expect(User.column_names.grep(/role|admin|gm|mj/i)).to be_empty
    end

    it "grants update? to the game master of X only, never to its players, whatever their number" do
      fill_with_players(party_x, 3)

      expect(PartyMembership.where(party: party_x, role: player_role).map { |m| policy(m.user, party_x).update? }).to all(be(false))
    end
  end
end
