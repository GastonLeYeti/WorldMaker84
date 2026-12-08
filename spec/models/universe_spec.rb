require "rails_helper"

# Acceptance (ticket "Modèle Universe"), criteria 1 (model side), 3 and 5. The
# contract (column names) is at the top of spec/factories/universes.rb.
RSpec.describe "Universe model", type: :model do
  let(:game_master) { create(:user) }

  # True when the block is refused: it returns false, or raises an Active
  # Record error. Nothing must have been written afterwards.
  def refused?
    result = yield
    result == false || result.nil?
  rescue ActiveRecord::ActiveRecordError
    true
  end

  describe "validation: an unusable universe is never written" do
    it "refuses a non official universe without an owner, with a validation error and no row" do
      universe = Universe.new(name: "Orphan", official: false, owner: nil)

      expect { expect(universe.save).to be(false) }.not_to change(Universe, :count)
      expect(universe.errors).not_to be_empty
    end

    it "refuses an official universe that has an owner, with a validation error and no row" do
      universe = Universe.new(name: "Seed with owner", official: true, owner: game_master)

      expect { expect(universe.save).to be(false) }.not_to change(Universe, :count)
      expect(universe.errors).not_to be_empty
    end

    it "refuses a universe without a name (nil, empty and blank), with a validation error on the name" do
      [ nil, "", "   " ].each do |name|
        universe = Universe.new(name: name, official: false, owner: game_master)

        expect { expect(universe.save).to be(false) }.not_to change(Universe, :count)
        expect(universe.errors[:name]).to be_present
      end
    end

    it "raises RecordInvalid with create! on each invalid case" do
      expect { Universe.create!(name: "Orphan", official: false) }.to raise_error(ActiveRecord::RecordInvalid)
      expect { Universe.create!(name: "Seed", official: true, owner: game_master) }.to raise_error(ActiveRecord::RecordInvalid)
      expect { Universe.create!(name: nil, owner: game_master) }.to raise_error(ActiveRecord::RecordInvalid)
    end

    it "accepts an official universe without an owner and a universe of a game master" do
      expect(build(:universe, :official)).to be_valid
      expect(build(:universe, owner: game_master)).to be_valid
    end

    it "does not let an update turn a valid universe into an invalid one (owner removed)" do
      universe = create(:universe, owner: game_master)

      expect(refused? { universe.update(owner: nil) }).to be(true)
      expect(Universe.find(universe.id).owner_id).to eq(game_master.id)
    end
  end

  describe "an official universe is read only" do
    let!(:official) { create(:universe, :official, name: "Valmorne") }

    it "cannot be renamed, and keeps its stored attributes" do
      stored = Universe.find(official.id).attributes

      expect(refused? { official.update(name: "Renamed") }).to be(true)
      expect(refused? { Universe.find(official.id).update!(name: "Renamed again") }).to be(true)
      expect(Universe.find(official.id).attributes).to eq(stored)
    end

    it "cannot be given to a game master or turned into a non official one" do
      stored = Universe.find(official.id).attributes

      expect(refused? { official.update(owner: game_master) }).to be(true)
      expect(refused? { Universe.find(official.id).update(official: false, owner: game_master) }).to be(true)
      expect(Universe.find(official.id).attributes).to eq(stored)
    end

    it "cannot be destroyed" do
      expect(refused? { official.destroy }).to be(true)
      expect(refused? { Universe.find(official.id).destroy! }).to be(true)
      expect(Universe.exists?(official.id)).to be(true)
    end

    it "does not prevent a game master universe from being renamed and destroyed by its owner" do
      own = create(:universe, owner: game_master)

      expect(own.update(name: "Renamed")).to be(true)
      expect(own.destroy).to be_truthy
      expect(Universe.exists?(own.id)).to be(false)
    end
  end

  describe "a blank universe of a game master" do
    let(:blank) { create(:universe, :blank, owner: game_master) }

    it "belongs to its game master and is not official" do
      expect(blank.owner).to eq(game_master)
      expect(blank.official).to be(false)
    end

    it "owns no referential content: no row references it from any other table" do
      referencing = ActiveRecord::Base.connection.tables.select do |table|
        ActiveRecord::Base.connection.columns(table).any? { |column| column.name == "universe_id" }
      end

      counts = referencing.sum { |table| ActiveRecord::Base.connection.select_value("SELECT COUNT(*) FROM #{table} WHERE universe_id = #{blank.id}").to_i }

      expect(counts).to eq(0)
    end

    it "carries no characteristic of its own: the six characteristics stay those of the engine" do
      characteristic = /strength|dexterity|constitution|intelligence|wisdom|charisma|force|dexterite|sagesse|charisme|characteristic|ability|stat/i

      expect(Universe.column_names.grep(characteristic)).to be_empty
    end
  end
end
