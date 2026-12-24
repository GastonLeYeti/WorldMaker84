require "rails_helper"

# Acceptance (tactical combat), "Formes de zone": every area weapon carries its
# shape and its size, checked by the model and by the database; the existing
# ones become circles of radius 1; the copy of an official universe keeps them.
# Contract: spec/support/tactical_combat_helpers.rb.
RSpec.describe "Armory area shape", type: :model do
  let(:universe) { create(:universe) }
  let(:connection) { ActiveRecord::Base.connection }
  let(:sizes) { { "cell" => [ 0 ], "cross" => [ 1, 2, 3 ], "circle" => [ 1, 2, 3 ], "line" => [ 3, 5, 7 ], "cone" => [ 2, 3, 4 ] } }

  def weapon(range_type, shape, size)
    build(:armory, universe: universe, range_type: range_type, area_shape: shape, area_size: size)
  end

  def stored?(range_type, shape, size)
    Armory.transaction(requires_new: true) do
      Armory.insert!({ universe_id: universe.id, name: "Objet #{SecureRandom.hex(3)}", kind: "ranged",
                       range_type: range_type, area_shape: shape, area_size: size })
    end
    true
  rescue ActiveRecord::StatementInvalid
    false
  end

  it "accepts every shape with each of its sizes, in the model and in the database" do
    pairs = sizes.flat_map { |shape, list| list.map { |size| [ shape, size ] } }

    expect(pairs.reject { |shape, size| weapon("area", shape, size).valid? }).to be_empty
    expect(pairs.reject { |shape, size| stored?("area", shape, size) }).to be_empty
    expect(stored?("targeted", nil, nil)).to be(true)
  end

  { "an area weapon without shape nor size" => [ "area", nil, nil, :area_shape ],
    "an area weapon without size" => [ "area", "circle", nil, :area_size ],
    "an area weapon without shape" => [ "area", nil, 1, :area_shape ],
    "an unknown shape" => [ "area", "ring", 1, :area_shape ],
    "a circle of radius 4" => [ "area", "circle", 4, :area_size ],
    "a line of 4 cells" => [ "area", "line", 4, :area_size ],
    "a cone of 1 cell" => [ "area", "cone", 1, :area_size ],
    "a cell with a size" => [ "area", "cell", 1, :area_size ],
    "a targeted weapon with a shape" => [ "targeted", "circle", 1, :area_shape ],
    "a targeted weapon with a size alone" => [ "targeted", nil, 1, :area_size ] }.each do |label, (range_type, shape, size, attribute)|
    it "refuses #{label}, in the model and in the database" do
      refused = weapon(range_type, shape, size)

      expect(refused).not_to be_valid
      expect(refused.errors[attribute]).to be_present
      expect(stored?(range_type, shape, size)).to be(false)
    end
  end

  describe "migration of the existing weapons" do
    after { Armory.reset_column_information }

    def migrations
      ActiveRecord::Base.connection_pool.migration_context.migrations
                        .select { |migration| File.read(migration.filename).match?(/\barea_shape\b/) }
    end

    def run(direction)
      list = direction == :down ? migrations.reverse : migrations
      ActiveRecord::Migration.suppress_messages { list.each { |migration| migration.migrate(direction) } }
      Armory.reset_column_information
    end

    def insert_legacy(name, range_type)
      connection.execute(<<~SQL.squish)
        INSERT INTO armories (universe_id, name, kind, range_type, created_at, updated_at)
        VALUES (#{universe.id.to_i}, #{connection.quote(name)}, 'ranged', #{connection.quote(range_type)}, now(), now())
      SQL
    end

    it "makes the area ones circles of radius 1 and leaves the others without shape" do
      expect(migrations).not_to be_empty
      run(:down)
      insert_legacy("Baliste", "area")
      insert_legacy("Arc", "targeted")
      run(:up)

      expect(Armory.where(universe: universe).order(:name).pluck(:name, :area_shape, :area_size))
        .to eq([ [ "Arc", nil, nil ], [ "Baliste", "circle", 1 ] ])
    end
  end

  it "is kept by the copy of an official universe" do
    official = create(:universe, :official)
    create(:armory, :area, universe: official, area_shape: "cone", area_size: 3)

    copy = OfficialUniverseCopier.call(universe_id: official.id, owner: create(:user))

    expect(copy.armories.pluck(:area_shape, :area_size)).to eq([ [ "cone", 3 ] ])
  end

  describe "official seeds", :universe_seed do
    def loaded_dynamite(&change)
      folder = seed_copy { |seed| seed.edit_entry("weapons.json", "Bâton de dynamite", &change) }
      seed_loader.load!(folder)
      Armory.find_by!(name: "Bâton de dynamite").attributes.slice("area_shape", "area_size")
    end

    it "loads an area weapon without shape as a circle of radius 1" do
      expect(loaded_dynamite { |entry| entry["damage"] = "2d6" }).to eq("area_shape" => "circle", "area_size" => 1)
    end

    it "loads the shape and the size given" do
      expect(loaded_dynamite { |entry| entry.merge!("area_shape" => "line", "area_size" => 5) })
        .to eq("area_shape" => "line", "area_size" => 5)
    end
  end
end
