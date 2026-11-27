require "rails_helper"

# Acceptance (Trello ajIkHmJO "Chargeur de seeds JSON"), criterion 3: an
# official universe loaded by the seed loader is never modifiable from the
# application, by a game master or a visitor. Contract of the loader:
# spec/services/universe_seed_loader_spec.rb. No route edits a universe or its
# referential yet: the refusal is checked on the Pundit policies every
# controller must go through, and on the read-only Universe record.
RSpec.describe "Official universe loaded from seeds", :universe_seed, type: :model do
  let(:game_master) { create(:user) }
  let!(:own_universe) { create(:universe, owner: game_master) }

  before { seed_loader.load!(seed_copy) }

  def official = Universe.find_by!(name: "Monde d'essai", official: true)

  # Every element of the loaded referential, with the model it belongs to.
  def elements
    [ Race, Job, Armory, Creature ].flat_map { |model| model.where(universe_id: official.id).to_a }
  end

  # Snapshot of the universe and of all its elements, as stored.
  def snapshot
    [ official.attributes ] + elements.map(&:attributes) + [ ArmoryRace.count, ArmoryJob.count ]
  end

  def policy(user, record) = Pundit.policy!(user, record)

  describe "criterion 3: given an official universe loaded, when a game master or a visitor tries to modify or " \
           "delete the universe or one of its elements from the application" do
    it "loads a referential to protect (guard against an empty loop)" do
      expect(elements.size).to eq(9)
    end

    it "denies update and destroy of the universe to a game master and to a visitor" do
      [ game_master, nil ].each do |account|
        expect(policy(account, official).update?).to be(false)
        expect(policy(account, official).destroy?).to be(false)
      end
    end

    it "denies create, update and destroy of every element to a game master and to a visitor" do
      [ game_master, nil ].each do |account|
        elements.each do |element|
          rights = %i[create? update? destroy?].index_with { |right| policy(account, element).public_send(right) }
          expect(rights).to eq(create?: false, update?: false, destroy?: false), "#{element.class} #{element.name}"
        end
      end
    end

    it "denies a game master a new element forged into the official universe" do
      [ build(:race, universe: official), build(:job, universe: official),
        build(:armory, universe: official), build(:creature, universe: official) ].each do |forged|
        expect { Pundit.authorize(game_master, forged, :create?) }.to raise_error(Pundit::NotAuthorizedError)
      end
    end

    it "denies a game master moving an element of the official universe into his own universe" do
      race = Race.find_by!(universe_id: official.id, name: "Humain")
      race.universe = own_universe

      expect(policy(game_master, race).update?).to be(false)
    end

    it "refuses the attempts through Pundit and leaves the universe and its elements unchanged" do
      before = snapshot

      ([ official ] + elements).each do |record|
        %i[update? destroy?].each do |right|
          expect { Pundit.authorize(game_master, record, right) }.to raise_error(Pundit::NotAuthorizedError)
        end
      end

      expect(snapshot).to eq(before)
    end

    it "keeps the universe record read only even if a write bypasses the policy" do
      before = snapshot

      expect { official.update!(name: "Renamed") }.to raise_error(ActiveRecord::ReadOnlyRecord)
      expect { official.destroy! }.to raise_error(ActiveRecord::ActiveRecordError)
      expect(snapshot).to eq(before)
    end
  end
end
