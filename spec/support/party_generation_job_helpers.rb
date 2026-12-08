# Helpers for the asynchronous party generation specs (ticket "Lancement
# asynchrone de la génération d'une partie").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - `PartyGeneration.launch(party)` is the single entry point that starts the
#   generation of a party "en génération": it only enqueues
#   `PartyGenerationJob.perform_later(party.id)` (the party id, an Integer, is
#   the only argument) and returns at once; nothing is generated in the caller;
# - `PartyGenerationJob#perform(party_id)` loads the party itself (never a
#   serialized record), does nothing when the party is gone or is no longer
#   "generating", otherwise calls `PartyGeneration.generate(party)`:
#   a normal return means success (status "ready"), any StandardError raised
#   means failure (status "failed"). The job never lets the error escape and
#   never retries (no `retry_on`);
# - `PartyGeneration.generate(party)` is the generation seam: the specs stub it
#   to make the generation succeed, fail, or cancel the party in the middle;
# - the outcome is broadcast on the personal channel of the game master,
#   `PartyGenerationChannel.broadcast_to(game_master, payload)`, with the
#   payload `{ "event" => "generation_ready" | "generation_failed",
#   "party_id" => <id> }` (extra keys allowed, never an e-mail address);
# - `PartyGenerationChannel` streams `stream_for current_user` (a personal
#   stream per account), is receive-only (no action method).
module PartyGenerationJobHelpers
  READY_EVENT = "generation_ready".freeze
  FAILED_EVENT = "generation_failed".freeze

  # The :test adapter keeps jobs in memory (nothing runs by itself) so that the
  # specs decide when a job is performed.
  def with_test_queue_adapter
    previous = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    yield
  ensure
    ActiveJob::Base.queue_adapter = previous
  end

  # A party "en génération" with its game master, a player and an account that
  # belongs to no party.
  def build_generating_table
    party = create(:party, :generating)
    @game_master = create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) }
    @player = create(:user).tap { |user| create(:party_membership, :player, party: party, user: user) }
    @stranger = create(:user)
    party
  end

  attr_reader :game_master, :player, :stranger

  def status_of(party) = Party.where(id: party.id).pick(:status)

  def stored_updated_at(party) = Party.where(id: party.id).pick(:updated_at)

  # Removes the party like a cancellation does (memberships first: the
  # database restricts the deletion of a party that still has members).
  def cancel_party(party)
    PartyMembership.where(party_id: party.id).delete_all
    Party.where(id: party.id).delete_all
  end

  def row_counts
    [ Party, PartyMembership, User ].to_h { |model| [ model.name, model.count ] }
  end

  def run_job(party_id) = PartyGenerationJob.perform_now(party_id)

  def broadcasts_to(account)
    ActionCable.server.pubsub.broadcasts(PartyGenerationChannel.broadcasting_for(account))
  end

  def decoded_broadcasts_to(account) = broadcasts_to(account).map { |raw| JSON.parse(raw) }
end

RSpec.configure do |config|
  config.include PartyGenerationJobHelpers, type: :party_generation_job
  config.include PartyGenerationJobHelpers, type: :channel
  config.around(:each, type: :party_generation_job) { |example| with_test_queue_adapter { example.run } }
end
