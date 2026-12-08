# Helpers for the Party generation status specs. Models are only referenced
# inside methods, so that an absent feature makes the examples fail instead
# of breaking the suite load.
#
# Contract asked of the developer (stated in the ticket comment):
# - `Party` declares an enum `status` with exactly three keys: "generating"
#   (or "en_generation"), "ready" (or "prete") and "failed" (or "failure",
#   "echec"); the enum scopes are the Rails ones (`Party.generating`,
#   `Party.ready`, `Party.failed`);
# - a party created without a status is "generating";
# - the status column is checked in the database (CHECK constraint or
#   equivalent) and NOT NULL;
# - the locale keys under `fr.yml` are reachable through
#   `Party.human_attribute_name("status.<key>")`-style lookups OR any key
#   path containing the status key under a `parties`/`party`/`statuses`
#   namespace: the spec only requires that the three French labels exist.
module PartyGenerationStatusHelpers
  STATUS_PATTERNS = {
    generating: /\A(generating|en_generation)\z/,
    ready: /\A(ready|prete)\z/,
    failed: /\A(failed|failure|echec)\z/
  }.freeze

  EXPECTED_LABELS = {
    generating: "En génération",
    ready: "Prête",
    failed: "Échec"
  }.freeze

  def status_key(name)
    Party.statuses.keys.find { |key| key.match?(STATUS_PATTERNS.fetch(name)) }
  end

  def create_party_with_status(name, party_name: "Table #{SecureRandom.hex(3)}")
    FactoryBot.create(:party, name: party_name, status: status_key(name))
  end

  def status_column
    Party.columns_hash.fetch("status")
  end

  def integer_status?
    status_column.type == :integer
  end

  # Value stored in the database for a status key.
  def stored_status(key)
    Party.statuses.fetch(key)
  end

  # Direct SQL update, bypassing every validation and callback. Wrapped in a
  # savepoint: a refused statement (CHECK violation) must not abort the
  # transaction of the example, which keeps reading afterwards.
  def update_status_sql(party, value)
    connection = ActiveRecord::Base.connection
    connection.transaction(requires_new: true) do
      connection.execute("UPDATE parties SET status = #{connection.quote(value)} WHERE id = #{party.id.to_i}")
    end
  end

  def stored_status_of(party)
    ActiveRecord::Base.connection.select_value("SELECT status FROM parties WHERE id = #{party.id.to_i}")
  end

  # Values outside the three statuses, as the database would receive them.
  def out_of_list_stored_values
    if integer_status?
      [ 99, -1 ]
    else
      [ "closed", "finished", "" ]
    end
  end

  # True when attempting the block is refused by validation or by the enum guard.
  def refused_by_model?
    result = yield
    result.respond_to?(:persisted?) ? !result.persisted? : result == false
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotSaved, ArgumentError
    true
  end
end

RSpec.configure { |config| config.include PartyGenerationStatusHelpers, type: :party_generation_status }
