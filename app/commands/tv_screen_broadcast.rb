# Single entry point to send something to the screen stream of a party. The
# message is built (and sent) only while the party has a usable link, so that
# no work is done for a table without screen and a cut or expired link
# receives nothing. Receive-only: the channel itself has no action.
class TvScreenBroadcast
  # Broadcasts the message returned by the block, when a screen may listen.
  def self.call(party_id)
    return unless TvLink.usable.exists?(party_id: party_id)

    message = yield
    ActionCable.server.broadcast(TvChannel.screen_stream(party_id), message) if message
  end
end
