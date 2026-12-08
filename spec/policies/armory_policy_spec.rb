require "rails_helper"

# Acceptance (Trello UysqIGNg "Modèle Armory"), criterion 1: the walls of the
# universe apply to its armories. Contract: spec/factories/armories.rb.
RSpec.describe "ArmoryPolicy", type: :model do
  let(:described_class) { "ArmoryPolicy".constantize }
  let(:armory_class) { "Armory".constantize }
  let(:gm_a) { create(:user, pseudo: "Alice") }
  let(:gm_b) { create(:user, pseudo: "Bastien") }
  let(:universe_a) { create(:universe, owner: gm_a) }
  let(:universe_b) { create(:universe, owner: gm_b) }
  let(:official) { create(:universe, :official) }
  let!(:armory_a) { create(:armory, universe: universe_a, name: "Secret de A") }
  let!(:armory_b) { create(:armory, universe: universe_b, name: "Secret de B") }
  let!(:official_armory) { create(:armory, universe: official, name: "Epee officielle") }

  def rights(user, record)
    %i[show? create? update? destroy?].index_with { |right| described_class.new(user, record).public_send(right) }
  end

  def scope_for(user) = described_class::Scope.new(user, armory_class).resolve

  it "is the policy Pundit resolves for an Armory" do
    expect(Pundit.policy!(gm_a, armory_a)).to be_a(described_class)
  end

  describe "criterion 1: given an armory of game master A, when game master B or a visitor loads or forges it" do
    it "denies every right to game master B" do
      expect(rights(gm_b, armory_a)).to eq(show?: false, create?: false, update?: false, destroy?: false)
    end

    it "denies every right to a visitor, without raising" do
      expect(rights(nil, armory_a)).to eq(show?: false, create?: false, update?: false, destroy?: false)
    end

    it "denies game master B a new armory built in the universe of A" do
      forged = armory_class.new(universe: universe_a, name: "Forged", range_type: "targeted")

      expect(described_class.new(gm_b, forged).create?).to be(false)
    end

    it "answers RecordNotFound for a forged id, as for an unknown id, without leaking the name" do
      unknown = armory_class.maximum(:id) + 1000

      expect { scope_for(gm_b).find(armory_a.id) }
        .to raise_error(ActiveRecord::RecordNotFound) { |error| expect(error.message).not_to include("Secret") }
      expect { scope_for(gm_b).find(unknown) }.to raise_error(ActiveRecord::RecordNotFound)
      expect(scope_for(nil).to_a).to eq([])
    end

    it "gives the owner every right on his armory, and his scope holds only his own and the official ones" do
      expect(rights(gm_a, armory_a)).to eq(show?: true, create?: true, update?: true, destroy?: true)
      expect(scope_for(gm_a).to_a).to contain_exactly(armory_a, official_armory)
    end
  end

  describe "criterion 1: given an armory of an official universe, when a game master tries to change it" do
    it "lets any signed-in game master read it, never write it" do
      [ gm_a, gm_b ].each do |account|
        expect(rights(account, official_armory)).to eq(show?: true, create?: false, update?: false, destroy?: false)
      end
    end

    it "refuses the creation, update and destruction by Pundit and leaves the armory unchanged" do
      before = official_armory.reload.attributes

      %i[create? update? destroy?].each do |right|
        expect { Pundit.authorize(gm_a, official_armory, right) }.to raise_error(Pundit::NotAuthorizedError)
      end
      forged = armory_class.new(universe: official, name: "Forged", range_type: "area")
      expect { Pundit.authorize(gm_a, forged, :create?) }.to raise_error(Pundit::NotAuthorizedError)

      expect(armory_class.find(official_armory.id).attributes).to eq(before)
    end
  end
end
