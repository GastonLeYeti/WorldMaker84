require "rails_helper"

# Acceptance (Trello l6NFjq2Y "Modele Character"), criteria 1 and 2: the
# walls of the table apply to the sheets. Contract: spec/factories/characters.rb.
# Matrix: visitor, stranger, player and game master of another table, player
# of the same table, owner, game master of the table.
RSpec.describe "CharacterPolicy", type: :model do
  let(:described_class) { "CharacterPolicy".constantize }
  let(:character_class) { "Character".constantize }
  let(:gm) { create(:user, pseudo: "Maitre") }
  let(:party) { create(:party) }
  let(:alice) { create(:user, pseudo: "Alice") }
  let(:bob) { create(:user, pseudo: "Bob") }
  let(:stranger) { create(:user, pseudo: "Etranger") }
  let(:other_gm) { create(:user, pseudo: "Autre MJ") }
  let(:other_party) { create(:party) }
  let(:other_player) { create(:user, pseudo: "Autre joueur") }
  let!(:gm_membership) { create(:party_membership, :game_master, party: party, user: gm) }
  let!(:alice_sheet) { create(:character, party: party, user: alice) }
  let!(:bob_sheet) { create(:character, party: party, user: bob) }
  let!(:other_gm_membership) { create(:party_membership, :game_master, party: other_party, user: other_gm) }
  let!(:other_sheet) { create(:character, party: other_party, user: other_player) }

  def rights(user, record)
    %i[show? update? destroy?].index_with { |right| described_class.new(user, record).public_send(right) }
  end

  def scope_for(user) = described_class::Scope.new(user, character_class).resolve

  let(:denied) { { show?: false, update?: false, destroy?: false } }

  it "is the policy Pundit resolves for a Character" do
    expect(Pundit.policy!(alice, alice_sheet)).to be_a(described_class)
  end

  describe "criterion 1: outside the table" do
    it "denies a visitor everything, without raising" do
      expect(rights(nil, alice_sheet)).to eq(denied)
      expect(scope_for(nil).to_a).to eq([])
    end

    it "denies an account with no table everything" do
      expect(rights(stranger, alice_sheet)).to eq(denied)
    end

    it "denies a player of another table everything" do
      expect(rights(other_player, alice_sheet)).to eq(denied)
    end

    it "denies the game master of another party everything" do
      expect(rights(other_gm, alice_sheet)).to eq(denied)
    end

    it "answers RecordNotFound for a forged id, as for an unknown one, without leaking anything" do
      unknown = character_class.maximum(:id) + 1000

      [ stranger, other_player, other_gm ].each do |outsider|
        expect { scope_for(outsider).find(alice_sheet.id) }.to raise_error(ActiveRecord::RecordNotFound)
        expect { scope_for(outsider).find(unknown) }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    it "refuses an account that is not a player of the party the creation of a sheet in it" do
      forged = build(:character, party: party, user: stranger)
      PartyMembership.where(party: party, user: stranger).delete_all

      expect(described_class.new(stranger, forged).create?).to be(false)
    end
  end

  describe "criterion 2: same table" do
    it "lets the owner read and modify his own sheet, never destroy it" do
      expect(rights(alice, alice_sheet)).to eq(show?: true, update?: true, destroy?: false)
    end

    it "lets the owner create his own sheet" do
      fresh = build(:character, party: party, user: create(:user))
      expect(described_class.new(fresh.user, fresh).create?).to be(true)
    end

    it "denies player A reading or modifying the sheet of player B" do
      expect(rights(alice, bob_sheet)).to eq(denied)
      expect(rights(bob, alice_sheet)).to eq(denied)
    end

    it "denies player A creating a sheet in the name of player B" do
      forged = build(:character, party: party, user: bob)

      expect(described_class.new(alice, forged).create?).to be(false)
    end

    it "refuses player A by Pundit on the sheet of B" do
      expect { Pundit.authorize(alice, bob_sheet, :show?) }.to raise_error(Pundit::NotAuthorizedError)
      expect { Pundit.authorize(alice, bob_sheet, :update?) }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "lets the game master read every sheet of his table but modify none" do
      [ alice_sheet, bob_sheet ].each do |sheet|
        expect(rights(gm, sheet)).to eq(show?: true, update?: false, destroy?: false)
      end
    end

    it "keeps the scope of a player to his own sheet" do
      expect(scope_for(alice).to_a).to contain_exactly(alice_sheet)
      expect { scope_for(alice).find(bob_sheet.id) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "gives the game master the sheets of his table only" do
      expect(scope_for(gm).to_a).to contain_exactly(alice_sheet, bob_sheet)
      expect(scope_for(other_gm).to_a).to contain_exactly(other_sheet)
    end
  end
end
