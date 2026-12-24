require "rails_helper"

# A guest list longer than the maximum must not tell which identifiers exist.
RSpec.describe PreparedInviteeResolution do
  let!(:game_master) { create(:user) }
  let!(:account) { create(:user) }
  let(:too_many) { [ I18n.t("parties.prepared_invitees.errors.too_many") ] }

  def resolve(readable_ids) = described_class.new(readable_ids: readable_ids, game_master: game_master).call

  # Every SQL statement on the accounts issued by the block.
  def account_queries(&block)
    queries = []
    record = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?('"users"') }
    ActiveSupport::Notifications.subscribed(record, "sql.active_record", &block)
    queries
  end

  def unknown_ids(count) = Array.new(count) { |index| format("#ZZZ-%04d", index) }

  it "answers an oversized list with the only message « too many », without any query on the accounts" do
    result = nil
    queries = account_queries { result = resolve(unknown_ids(500) + [ account.readable_id ]) }

    expect(queries).to be_empty
    expect(result.errors).to eq(too_many)
    expect(result.accounts).to be_empty
    expect(result).not_to be_valid
  end

  it "counts the entries received, before the duplicates and the blank ones are left out" do
    expect(resolve([ account.readable_id ] * 11).errors).to eq(too_many)
    expect(resolve([ account.readable_id ] + ([ "" ] * 10)).errors).to eq(too_many)
  end

  it "still resolves a list of 10 entries and names the unknown ones" do
    result = nil
    queries = account_queries { result = resolve(unknown_ids(9) + [ account.readable_id ]) }

    expect(queries.size).to eq(1)
    expect(result.accounts).to eq([ account ])
    expect(result.errors.size).to eq(9)
  end
end
