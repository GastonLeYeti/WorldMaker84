require "rails_helper"

# Acceptance (ticket "Modèle Universe"), criteria 1, 2 and 4: a game master
# sees and changes his own universes only; official universes are visible to
# any signed-in account, writable by nobody; a universe of another game master
# is absent from the scope and found as an unknown one (RecordNotFound, which
# the application renders as a 404). The contract is at the top of
# spec/factories/universes.rb.
RSpec.describe "UniversePolicy", type: :model do
  let(:gm_a) { create(:user, pseudo: "Alice") }
  let(:gm_b) { create(:user, pseudo: "Bastien") }
  let!(:official) { create(:universe, :official, name: "Valmorne officiel") }
  let!(:universe_a) { create(:universe, owner: gm_a, name: "Cendres secrètes d'Alice") }
  let!(:universe_b) { create(:universe, owner: gm_b, name: "Brumes de Bastien") }

  def policy(user, record) = UniversePolicy.new(user, record)
  def scope_for(user) = UniversePolicy::Scope.new(user, Universe).resolve
  def rights(user, record) = %i[show? update? destroy?].index_with { |right| policy(user, record).public_send(right) }

  it "is the policy Pundit resolves for a Universe" do
    expect(Pundit.policy!(gm_a, universe_a)).to be_a(UniversePolicy)
  end

  describe "an official universe" do
    it "is readable by any signed-in account, writable by nobody (not even a game master)" do
      [ gm_a, gm_b, create(:user) ].each do |account|
        expect(rights(account, official)).to eq(show?: true, update?: false, destroy?: false)
      end
    end

    it "is denied to a visitor, for every right, without raising" do
      expect(rights(nil, official)).to eq(show?: false, update?: false, destroy?: false)
    end

    it "stays unchanged and present after a game master tries to update or destroy it through the model" do
      stored = Universe.find(official.id).attributes

      [ -> { official.update(name: "Hacked") }, -> { official.destroy } ].each do |attempt|
        begin
          attempt.call
        rescue ActiveRecord::ActiveRecordError
          nil
        end
      end

      expect(Universe.find(official.id).attributes).to eq(stored)
    end
  end

  describe "the universe of a game master" do
    it "gives its owner show?, update? and destroy?" do
      expect(rights(gm_a, universe_a)).to eq(show?: true, update?: true, destroy?: true)
    end

    it "denies another game master every right on it" do
      expect(rights(gm_b, universe_a)).to eq(show?: false, update?: false, destroy?: false)
    end

    it "denies a visitor every right on it, without raising" do
      expect(rights(nil, universe_a)).to eq(show?: false, update?: false, destroy?: false)
    end

    it "denies an account who owns nothing every right on it" do
      expect(rights(create(:user), universe_a)).to eq(show?: false, update?: false, destroy?: false)
    end
  end

  describe "the scope (list of the visible universes)" do
    it "lists the official universes and the own ones, never those of another game master" do
      expect(scope_for(gm_a).to_a).to contain_exactly(official, universe_a)
      expect(scope_for(gm_b).to_a).to contain_exactly(official, universe_b)
    end

    it "lists only the official universes for an account that owns none" do
      expect(scope_for(create(:user)).to_a).to contain_exactly(official)
    end

    it "lists nothing for a visitor, without raising" do
      expect { scope_for(nil).to_a }.not_to raise_error
      expect(scope_for(nil).to_a).to be_empty
    end

    it "does not reveal the existence nor the name of the universe of another game master when searched by a forged id" do
      expect { scope_for(gm_b).find(universe_a.id) }.to raise_error(ActiveRecord::RecordNotFound) do |error|
        expect(error.message).not_to include("Cendres")
        expect(error.message).not_to include("Alice")
      end
      expect { scope_for(nil).find(universe_a.id) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "answers the same error for a universe of another game master and for an id that does not exist" do
      unknown = Universe.maximum(:id) + 1000

      expect { scope_for(gm_b).find(universe_a.id) }.to raise_error(ActiveRecord::RecordNotFound)
      expect { scope_for(gm_b).find(unknown) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "finds the official universe and its own universe by id" do
      expect(scope_for(gm_a).find(official.id)).to eq(official)
      expect(scope_for(gm_a).find(universe_a.id)).to eq(universe_a)
    end
  end
end
