require "rails_helper"

# Acceptance (Trello DHJZ3YGp "Armory : attributs d'arme"), criterion 4 and
# the reversibility of criterion 5. The migration(s) of the ticket are found
# by content: migrations after the creation of `armories` that touch the
# `armories` table and introduce `kind`, `damage` or `rarity`. They are run down then up inside
# the transaction of the example (PostgreSQL DDL is transactional), so the
# test database is restored at the end.
RSpec.describe "Armory weapon attributes migration", type: :model do
  let(:create_armories_version) { 20_261_026_230_000 }
  let(:armory_class) { "Armory".constantize }
  let(:connection) { ActiveRecord::Base.connection }
  let(:universe) { create(:universe) }
  let(:orc) { create(:race, universe: universe, name: "Orc") }
  let(:warrior) { create(:job, universe: universe, name: "Guerrier") }

  after { armory_class.reset_column_information }

  def weapon_attribute_migrations
    ActiveRecord::Base.connection_pool.migration_context.migrations.select do |migration|
      source = File.read(migration.filename)
      migration.version > create_armories_version && source.include?("armories") &&
        source.match?(/\b(kind|damage|rarity|area_shape)\b/)
    end
  end

  def run_migrations(direction)
    migrations = weapon_attribute_migrations
    migrations = migrations.reverse if direction == :down
    ActiveRecord::Migration.suppress_messages { migrations.each { |migration| migration.migrate(direction) } }
    armory_class.reset_column_information
  end

  # Inserts an armory with the columns that existed before the migration only.
  def insert_legacy_armory(name:, range_type:, all_races:, all_jobs:)
    connection.select_value(<<~SQL.squish)
      INSERT INTO armories (universe_id, name, range_type, all_races, all_jobs, created_at, updated_at)
      VALUES (#{universe.id.to_i}, #{connection.quote(name)}, #{connection.quote(range_type)},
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

  it "exists as a migration of the armories table introducing the weapon attributes" do
    expect(weapon_attribute_migrations).not_to be_empty
  end

  describe "criterion 4: given an arsenal item created before the migration, when it is migrated and reloaded" do
    it "stays valid, with its race / job restrictions and its range type unchanged" do
      expect(weapon_attribute_migrations).not_to be_empty
      orc_id = orc.id
      warrior_id = warrior.id
      run_migrations(:down)
      targeted_id = insert_legacy_armory(name: "Hache orque", range_type: "targeted", all_races: false, all_jobs: true)
      insert_legacy_restriction("armory_races", "race_id", targeted_id, orc_id)
      area_id = insert_legacy_armory(name: "Baliste", range_type: "area", all_races: true, all_jobs: false)
      insert_legacy_restriction("armory_jobs", "job_id", area_id, warrior_id)

      run_migrations(:up)

      targeted = armory_class.find(targeted_id)
      area = armory_class.find(area_id)
      expect([ targeted.valid?, area.valid? ]).to eq([ true, true ])
      expect([ targeted.range_type, targeted.all_races, targeted.all_jobs, targeted.allowed_races.map(&:id) ])
        .to eq([ "targeted", false, true, [ orc_id ] ])
      expect([ area.range_type, area.all_races, area.all_jobs, area.allowed_jobs.map(&:id) ])
        .to eq([ "area", true, false, [ warrior_id ] ])
    end
  end

  describe "criterion 5: the migration is reversible" do
    it "goes down without error, removing the weapon attributes and restoring the NOT NULL range type" do
      expect(weapon_attribute_migrations).not_to be_empty
      run_migrations(:down)

      columns = connection.columns("armories").index_by(&:name)
      expect(columns.keys & %w[kind damage range rarity]).to eq([])
      expect(columns.fetch("range_type").null).to be(false)

      run_migrations(:up)
      expect(connection.columns("armories").map(&:name)).to include("kind", "damage", "range", "rarity")
    end
  end
end
