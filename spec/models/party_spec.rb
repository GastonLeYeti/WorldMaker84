require "rails_helper"

# Acceptance (ticket "Modèle Party + PartyMembership minimal"): minimal Party
# and the contextual role lookup.
RSpec.describe "Party", type: :party_model do
  describe "creation" do
    it "persists a party with a name" do
      expect(FactoryBot.create(:party, name: "The Ashen Crown")).to be_persisted
    end

    it "refuses a party without a name" do
      expect(FactoryBot.build(:party, name: "")).not_to be_valid
    end
  end

  describe "#role_of (role of an account for a given party)" do
    let(:party_a) { create_party("A") }
    let(:party_b) { create_party("B") }
    let(:party_c) { create_party("C") }
    let(:account) { create_account }

    before do
      join(party_a, account, gm_role)
      join(party_b, account, player_role)
      party_c
    end

    it "returns the game master role for the party the account leads" do
      expect(party_a.role_of(account).to_s).to eq(gm_role)
    end

    it "returns the player role for the party the account plays in" do
      expect(party_b.role_of(account).to_s).to eq(player_role)
    end

    it "returns no role for a party the account has no link with" do
      expect(party_c.role_of(account)).to be_nil
    end

    it "reads the role from the membership only, never from the account" do
      expect(account).not_to respond_to(:role)
      expect(party_a.role_of(create_account)).to be_nil
    end
  end

  describe "memberships" do
    it "lists its memberships" do
      party = create_party
      join(party, create_account, gm_role)

      expect(party.party_memberships.count).to eq(1)
    end
  end
end
