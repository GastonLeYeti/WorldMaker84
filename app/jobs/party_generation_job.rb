# Runs the generation of a party outside of the request cycle and settles its
# status ("ready" or "failed") from the server side. Every write is guarded by
# the party still being "generating": a party that was cancelled or settled
# meanwhile is left untouched, without error and without notification.
# No retry: a failure settles the party, and relaunching is a manual action.
class PartyGenerationJob < ApplicationJob
  READY_EVENT = "generation_ready".freeze
  FAILED_EVENT = "generation_failed".freeze

  def perform(party_id)
    party = Party.generating.find_by(id: party_id)
    return if party.nil?

    generate(party)
    settle(party, :ready, READY_EVENT)
  rescue StandardError
    settle(party, :failed, FAILED_EVENT) if party
  end

  private

  def generate(party)
    PartyGeneration.generate(party)
  end

  # Moves the party from "generating" to +status+ in one conditional update,
  # then notifies the game master. Does nothing when the party is gone or no
  # longer "generating".
  def settle(party, status, event)
    settled = Party.generating.where(id: party.id).update_all(status: Party.statuses.fetch(status.to_s), updated_at: Time.current)
    notify_game_master(party, event) if settled.positive?
  end

  # Broadcasts the outcome on the personal stream of the game master only.
  def notify_game_master(party, event)
    game_master = User.joins(:party_memberships).find_by(party_memberships: { party_id: party.id, role: PartyMembership.roles.fetch("gm") })
    return if game_master.nil?

    PartyGenerationChannel.broadcast_to(game_master, { "event" => event, "party_id" => party.id })
  end
end
