require "rails_helper"

# Acceptance (Trello HtQqdZSn "Modèle Creature"), criterion 5. The migration
# of the ticket is found by content (it creates the `creatures` table). It is
# run down then up inside the transaction of the example (PostgreSQL DDL is
# transactional), so the test database is restored at the end. bin/ci green
# is checked by running bin/ci, outside RSpec.
RSpec.describe "Creature migration", type: :model do
  let(:connection) { ActiveRecord::Base.connection }

  after { "Creature".safe_constantize&.reset_column_information }

  def creature_migrations
    ActiveRecord::Base.connection_pool.migration_context.migrations.select do |migration|
      File.read(migration.filename).match?(/create_table[\s(]+["':]creatures\b/)
    end
  end

  def run_migrations(direction)
    migrations = direction == :down ? creature_migrations.reverse : creature_migrations
    ActiveRecord::Migration.suppress_messages { migrations.each { |migration| migration.migrate(direction) } }
  end

  describe "criterion 5: given the migration of the model, when it is run then rolled back" do
    it "exists as a migration creating the creatures table" do
      expect(creature_migrations).not_to be_empty
    end

    it "is reversible: the rollback drops the table, the migration recreates it with the same columns" do
      expect(creature_migrations).not_to be_empty
      columns_before = connection.columns("creatures").map { |column| [ column.name, column.sql_type, column.null ] }

      run_migrations(:down)
      expect(connection.table_exists?("creatures")).to be(false)

      run_migrations(:up)
      expect(connection.columns("creatures").map { |column| [ column.name, column.sql_type, column.null ] })
        .to match_array(columns_before)
    end

    it "leaves db/schema.rb up to date with the creatures table and the latest migration version" do
      schema = Rails.root.join("db/schema.rb").read
      latest = ActiveRecord::Base.connection_pool.migration_context.migrations.map(&:version).max

      expect(schema).to include('create_table "creatures"')
      expect(schema).to include("define(version: #{latest.to_s.sub(/(\d{4})(\d{2})(\d{2})/, '\1_\2_\3_')}")
    end
  end
end
