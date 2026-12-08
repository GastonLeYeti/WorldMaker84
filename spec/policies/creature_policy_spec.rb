require "rails_helper"

# Acceptance (Trello HtQqdZSn "Modèle Creature"), criterion 2: an official
# universe is read only and the universe of another game master is out of
# reach. Contract: spec/factories/creatures.rb. No route exposes creatures in
# this ticket: the 404 is the RecordNotFound of the policy scope, which the
# controllers turn into a 404.
RSpec.describe "CreaturePolicy", type: :model do
  let(:described_class) { "CreaturePolicy".constantize }
  let(:creature_class) { "Creature".constantize }
  let(:gm_a) { create(:user, pseudo: "Alice") }
  let(:gm_b) { create(:user, pseudo: "Bastien") }
  let(:universe_a) { create(:universe, owner: gm_a) }
  let(:universe_b) { create(:universe, owner: gm_b) }
  let(:official) { create(:universe, :official) }
  let!(:creature_a) { create(:creature, universe: universe_a, name: "Secret de A") }
  let!(:creature_b) { create(:creature, universe: universe_b, name: "Secret de B") }
  let!(:official_creature) { create(:creature, universe: official, name: "Loup officiel") }

  def rights(user, record)
    %i[show? create? update? destroy?].index_with { |right| described_class.new(user, record).public_send(right) }
  end

  def scope_for(user) = described_class::Scope.new(user, creature_class).resolve

  def forged(universe) = build(:creature, universe: universe, name: "Forged")

  # Every right is refused through Pundit and the row stays as it was.
  def expect_refused_and_unchanged(user, record)
    before = creature_class.find(record.id).attributes

    %i[create? update? destroy?].each do |right|
      expect { Pundit.authorize(user, record, right) }.to raise_error(Pundit::NotAuthorizedError)
    end

    expect(creature_class.find(record.id).attributes).to eq(before)
  end

  it "is the policy Pundit resolves for a Creature" do
    expect(Pundit.policy!(gm_a, creature_a)).to be_a(described_class)
  end

  describe "criterion 2: given the universe of another game master, when a game master tries to create, update " \
           "or delete a creature in it" do
    it "denies every right to game master B, and to a visitor without raising" do
      [ gm_b, nil ].each do |account|
        expect(rights(account, creature_a)).to eq(show?: false, create?: false, update?: false, destroy?: false)
      end
    end

    it "denies game master B a new creature built in the universe of A" do
      expect { Pundit.authorize(gm_b, forged(universe_a), :create?) }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "refuses the update and the deletion by Pundit and leaves the creature of A unchanged" do
      expect_refused_and_unchanged(gm_b, creature_a)
    end

    it "denies game master B moving his own creature into the universe of A" do
      creature_b.universe = universe_a

      expect(described_class.new(gm_b, creature_b).update?).to be(false)
    end

    it "answers RecordNotFound (404) for a forged id, as for an unknown id, without leaking the name" do
      unknown = creature_class.maximum(:id) + 1000

      expect { scope_for(gm_b).find(creature_a.id) }
        .to raise_error(ActiveRecord::RecordNotFound) { |error| expect(error.message).not_to include("Secret") }
      expect { scope_for(gm_b).find(unknown) }.to raise_error(ActiveRecord::RecordNotFound)
      expect(scope_for(nil).to_a).to eq([])
    end

    it "gives the owner every right on his creature; his scope holds his own and the official ones only" do
      expect(rights(gm_a, creature_a)).to eq(show?: true, create?: true, update?: true, destroy?: true)
      expect(scope_for(gm_a).to_a).to contain_exactly(creature_a, official_creature)
    end
  end

  describe "criterion 2: given an official universe (read only), when a game master tries to create, update " \
           "or delete a creature in it" do
    it "lets any signed-in game master read it, never write it" do
      [ gm_a, gm_b ].each do |account|
        expect(rights(account, official_creature)).to eq(show?: true, create?: false, update?: false, destroy?: false)
      end
    end

    it "refuses the creation, update and deletion by Pundit and leaves the creature unchanged" do
      expect_refused_and_unchanged(gm_a, official_creature)
      expect { Pundit.authorize(gm_a, forged(official), :create?) }.to raise_error(Pundit::NotAuthorizedError)
      expect(creature_class.where(universe: official).count).to eq(1)
    end
  end
end
