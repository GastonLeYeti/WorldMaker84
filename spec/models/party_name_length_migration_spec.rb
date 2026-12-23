require "rails_helper"

# The bound of the name of a party applies to existing rows: longer names are
# truncated by the migration, which rolls back. Run inside the transaction of
# the example (PostgreSQL DDL is transactional).
RSpec.describe "Party name length migration", type: :model do
  let(:migration) do
    ActiveRecord::Base.connection_pool.migration_context.migrations
                      .find { |candidate| candidate.name == "LimitPartyNameLength" }
  end

  def run(direction)
    ActiveRecord::Migration.suppress_messages { migration.migrate(direction) }
  end

  it "truncates the longer names then bounds the column" do
    run(:down)
    long = create(:party)
    short = create(:party, name: "Table")
    long.update_column(:name, "é" * 120)

    run(:up)

    expect(long.reload.name).to eq("é" * 80)
    expect(short.reload.name).to eq("Table")
  end
end
