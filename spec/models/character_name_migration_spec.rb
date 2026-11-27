require "rails_helper"

# Acceptance (Trello GRKN6QQO "Nom de personnage"), criterion 3: a sheet that
# exists before the migration gets a non-empty name (fallback: the pseudo of
# its account, cut to 30 characters when longer) and the migration rolls back.
#
# The migration(s) of the ticket are found by content: migrations after the
# creation of `characters` that touch the `characters` table and introduce a
# `name` column. They are run down then up inside the transaction of the
# example (PostgreSQL DDL is transactional), so the test database is restored.
RSpec.describe "Character name migration", type: :model do
  let(:create_characters_version) { 20_261_027_100_000 }
  let(:connection) { ActiveRecord::Base.connection }
  let(:party) { create(:party) }
  let(:race) { create(:race, universe: party.universe) }
  let(:job) { create(:job, universe: party.universe) }
  let(:skill) { create(:skill) }

  after { Character.reset_column_information }

  def name_migrations
    ActiveRecord::Base.connection_pool.migration_context.migrations.select do |migration|
      source = File.read(migration.filename)
      migration.version > create_characters_version && source.match?(/\bcharacters\b/) && source.match?(/\bname\b/)
    end
  end

  def run_migrations(direction)
    migrations = name_migrations
    migrations = migrations.reverse if direction == :down
    ActiveRecord::Migration.suppress_messages { migrations.each { |migration| migration.migrate(direction) } }
    Character.reset_column_information
  end

  # A sheet of a player of the party, inserted with the columns that existed
  # before the migration only (no model callback, no pawn).
  def insert_legacy_character(pseudo)
    user = create(:user, pseudo: pseudo)
    create(:party_membership, :player, party: party, user: user)
    connection.select_value(<<~SQL.squish)
      INSERT INTO characters (party_id, user_id, race_id, job_id, bonus_skill_id,
                              strength_points, dexterity_points, constitution_points,
                              intelligence_points, wisdom_points, charisma_points, created_at, updated_at)
      VALUES (#{party.id.to_i}, #{user.id.to_i}, #{race.id.to_i}, #{job.id.to_i}, #{skill.id.to_i},
              2, 2, 2, 0, 0, 0, now(), now())
      RETURNING id
    SQL
  end

  it "exists as a migration of the characters table introducing the name" do
    expect(name_migrations).not_to be_empty
  end

  describe "criterion 3: given a sheet existing before the migration, when the migration runs, then it succeeds " \
           "and the sheet gets a non-empty name (fallback = pseudo of the account)" do
    before do
      expect(name_migrations).not_to be_empty
      [ race, job, skill ]
      run_migrations(:down)
    end

    it "names the existing sheet after the pseudo of its account" do
      id = insert_legacy_character("Lise")

      run_migrations(:up)

      expect(Character.find(id).name).to eq("Lise")
    end

    it "cuts a pseudo longer than 30 characters to its first 30 characters" do
      long_pseudo = "Grand Chevalier de la Lune Noire"
      id = insert_legacy_character(long_pseudo)

      run_migrations(:up)

      expect(long_pseudo.length).to be > 30
      expect(Character.find(id).name).to eq(long_pseudo.first(30))
    end

    it "leaves every migrated sheet valid and its name non-empty" do
      ids = [ insert_legacy_character("Lise"), insert_legacy_character("Grand Chevalier de la Lune Noire") ]

      run_migrations(:up)

      sheets = Character.where(id: ids).to_a
      expect(sheets.map(&:name)).to all(be_present)
      expect(sheets.map(&:valid?)).to all(be(true))
    end
  end

  describe "criterion 3: the migration is reversible" do
    it "goes down without error, removing the name column, then up again" do
      expect(name_migrations).not_to be_empty
      create(:character, party: party, race: race, job: job, bonus_skill: skill)

      expect { run_migrations(:down) }.not_to raise_error
      expect(connection.columns("characters").map(&:name)).not_to include("name")

      run_migrations(:up)
      expect(connection.columns("characters").map(&:name)).to include("name")
    end
  end
end
