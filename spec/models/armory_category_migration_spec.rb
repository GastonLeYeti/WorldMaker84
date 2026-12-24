require "rails_helper"

# Acceptance (Trello 3iDPXILm "Armory : catégorie d'objet"), criterion 4. The
# migration(s) of the ticket are found by content: migrations after the
# creation of `armories` that touch the `armories` table and introduce
# `category` or `armor_value`. They are run down then up inside the
# transaction of the example (PostgreSQL DDL is transactional), so the test
# database is restored at the end. The later migration of the area shapes runs
# along: its constraint would refuse the legacy area rows inserted here.
RSpec.describe "Armory category migration", type: :model do
  let(:create_armories_version) { 20_261_026_230_000 }
  let(:armory_class) { "Armory".constantize }
  let(:connection) { ActiveRecord::Base.connection }
  let(:universe) { create(:universe) }
  let(:orc) { create(:race, universe: universe, name: "Orc") }
  let(:warrior) { create(:job, universe: universe, name: "Guerrier") }

  after { armory_class.reset_column_information }

  def category_migrations
    ActiveRecord::Base.connection_pool.migration_context.migrations.select do |migration|
      source = File.read(migration.filename)
      migration.version > create_armories_version && source.include?("armories") &&
        source.match?(/\b(category|armor_value|area_shape)\b/)
    end
  end

  def run_migrations(direction)
    migrations = category_migrations
    migrations = migrations.reverse if direction == :down
    ActiveRecord::Migration.suppress_messages { migrations.each { |migration| migration.migrate(direction) } }
    armory_class.reset_column_information
  end

  # Inserts an armory with the columns that existed before the migration only.
  def insert_legacy_armory(name:, kind:, range_type:, all_races:, all_jobs:)
    connection.select_value(<<~SQL.squish)
      INSERT INTO armories (universe_id, name, kind, range_type, all_races, all_jobs, created_at, updated_at)
      VALUES (#{universe.id.to_i}, #{connection.quote(name)}, #{connection.quote(kind)}, #{connection.quote(range_type)},
              #{all_races}, #{all_jobs}, now(), now())
      RETURNING id
    SQL
  end

  def insert_legacy_restriction(table, column, armory_id, target_id)
    connection.execute(<<~SQL.squish)
      INSERT INTO #{table} (armory_id, #{column}, created_at, updated_at)
      VALUES (#{armory_id.to_i}, #{target_id.to_i}, now(), now())
    SQL
  end

  it "exists as a migration of the armories table introducing the category and the armor value" do
    expect(category_migrations).not_to be_empty
  end

  describe "criterion 4: given arsenal items created before the migration, when the migration runs then rolls back" do
    it "makes each of them a weapon of armor value 0, with its race / job restrictions intact" do
      expect(category_migrations).not_to be_empty
      orc_id = orc.id
      warrior_id = warrior.id
      run_migrations(:down)
      axe_id = insert_legacy_armory(name: "Hache orque", kind: "melee", range_type: nil, all_races: false, all_jobs: true)
      insert_legacy_restriction("armory_races", "race_id", axe_id, orc_id)
      ballista_id = insert_legacy_armory(name: "Baliste", kind: "ranged", range_type: "area", all_races: true, all_jobs: false)
      insert_legacy_restriction("armory_jobs", "job_id", ballista_id, warrior_id)

      run_migrations(:up)

      axe = armory_class.find(axe_id)
      ballista = armory_class.find(ballista_id)
      expect([ axe.category, axe.armor_value, ballista.category, ballista.armor_value ]).to eq([ "weapon", 0, "weapon", 0 ])
      expect([ axe.valid?, ballista.valid? ]).to eq([ true, true ])
      expect([ axe.all_races, axe.allowed_races.map(&:id) ]).to eq([ false, [ orc_id ] ])
      expect([ ballista.all_jobs, ballista.allowed_jobs.map(&:id) ]).to eq([ false, [ warrior_id ] ])
    end

    it "rolls back without error, removing the category and the armor value" do
      expect(category_migrations).not_to be_empty
      create(:armor, universe: universe)

      expect { run_migrations(:down) }.not_to raise_error
      expect(connection.columns("armories").map(&:name) & %w[category armor_value]).to eq([])

      run_migrations(:up)
      expect(connection.columns("armories").map(&:name)).to include("category", "armor_value")
    end
  end
end
