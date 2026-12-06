# Receive-only channel carrying the live attendance answers of a party to its
# whole table, game master and players alike (ADR-05 stream names). A dedicated
# stream, "party:<id>:planning", because PartyChannel gives a player the table
# stream only and that one carries the table view of the map. The role is read
# from PartyMembership. No action method: a client cannot make the server do or
# broadcast anything; answers are recorded over HTTP.
class PlanningChannel < ApplicationCable::Channel
  def subscribed
    return reject unless member?

    stream_from self.class.stream_name(params[:party_id])
  end

  def self.stream_name(party_id) = "party:#{party_id}:planning"

  def self.broadcast_update(party_id, message) = ActionCable.server.broadcast(stream_name(party_id), message)

  private

  def member?
    party_id = params[:party_id]
    return false unless party_id.is_a?(String) || party_id.is_a?(Integer)

    PartyMembership.exists?(user_id: current_user.id, party_id: party_id)
  end
end
