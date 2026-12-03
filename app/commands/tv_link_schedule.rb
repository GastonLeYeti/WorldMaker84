# Jobs and live effects attached to a TV link: the end-of-mode warning one
# hour before the deadline, the closing at the deadline, the signal itself and
# the disconnection of the screens.
module TvLinkSchedule
  module_function

  # Schedules the warning and the closing for the current deadline. Jobs of a
  # former deadline (before a prolongation) find another deadline and do nothing.
  def plan(link)
    deadline = link.expires_at
    TvLinkEndingSoonJob.set(wait_until: deadline - TvLink::WARNING_LEAD).perform_later(link.id, deadline.to_i)
    TvLinkExpiryJob.set(wait_until: deadline).perform_later(link.id, deadline.to_i)
  end

  # Tells the game master (with the invitation to extend) and the screen (the
  # bare notice, nothing it could act on) that the mode ends within an hour.
  def announce_ending(link)
    ActionCable.server.broadcast(TvChannel.game_master_stream(link.party_id), { event: "tv_ending_soon", extendable: true })
    ActionCable.server.broadcast(TvChannel.screen_stream(link.party_id), { event: "tv_ending_soon" })
  end

  # Tells the screen that the deadline moved (bare signal, so that it drops its
  # warning banner) and the game master the new deadline.
  def announce_extension(link)
    ActionCable.server.broadcast(TvChannel.screen_stream(link.party_id), { event: "tv_extended" })
    ActionCable.server.broadcast(
      TvChannel.game_master_stream(link.party_id),
      { event: "tv_extended", expires_at: link.expires_at.utc.iso8601 }
    )
  end

  # Closes every subscription opened with +link+. The connection class is
  # referenced first: it declares the identifiers that remote connections
  # accept, and a job worker never loads it otherwise.
  def disconnect(link)
    ApplicationCable::Connection
    ActionCable.server.remote_connections.where(current_user: nil, tv_link: link).disconnect
  end
end
