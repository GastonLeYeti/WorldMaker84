# The one place that reads and writes the presence of a party: which members
# have a tab open on the party channel and whether a TV screen is connected.
# Storage is the database, shared by every server process. A row counts while
# its expires_at is in the future; channels refresh their row every
# TOUCH_EVERY seconds, so a row left by a crashed process dies after TTL.
#
# Every change of the online state of a member or of the TV is broadcast, as
# an allow-listed message, on both streams of the party (the "tv_connected"
# key goes to the game master stream only).
class PartyPresence
  TTL = 90.seconds
  TOUCH_EVERY = 30.seconds

  class << self
    # Records a new subscription; broadcasts when it makes the member or the
    # TV come online. Returns the connection key.
    def register(party_id:, kind:, user_id: nil)
      key = SecureRandom.uuid
      changed = !online?(party_id, kind, user_id)
      ChannelPresence.create!(party_id: party_id, user_id: user_id, kind: kind, connection_key: key, expires_at: TTL.from_now)
      broadcast(party_id, kind) if changed
      key
    end

    # Removes a subscription; broadcasts when it was the last one of the member
    # or of the TV.
    def unregister(key)
      row = ChannelPresence.find_by(connection_key: key)
      return if row.nil?

      row.destroy!
      broadcast(row.party_id, row.kind) unless online?(row.party_id, row.kind, row.user_id)
    end

    # Pushes the expiry of a subscription forward. A row already reaped (the
    # process was paused longer than TTL) is registered again under its key.
    def touch(key, party_id:, kind:, user_id: nil)
      return if ChannelPresence.where(connection_key: key).update_all(expires_at: TTL.from_now, updated_at: Time.current).positive?

      changed = !online?(party_id, kind, user_id)
      ChannelPresence.create!(party_id: party_id, user_id: user_id, kind: kind, connection_key: key, expires_at: TTL.from_now)
      broadcast(party_id, kind) if changed
    end

    # Deletes the expired rows and broadcasts for each party where a member or
    # the TV went offline because of it.
    def reap!
      expired = ChannelPresence.expired.to_a
      return if expired.empty?

      # Re-checks the expiry in the delete itself: a row touched meanwhile stays.
      ChannelPresence.expired.where(id: expired.map(&:id)).delete_all
      expired.reject { |row| online?(row.party_id, row.kind, row.user_id) }.map { |row| [ row.party_id, row.kind ] }.uniq
             .each { |party_id, kind| broadcast(party_id, kind) }
    end

    # Presence of the party as the subscriber of +audience+ (:gm or :table) may
    # see it: no e-mail, no account id; "tv_connected" for the game master only.
    def snapshot(party_id, audience)
      data = { "members" => members(party_id) }
      data["tv_connected"] = tv_connected?(party_id) if audience.to_sym == :gm
      data
    end

    private

    def online?(party_id, kind, user_id)
      scope = ChannelPresence.live.where(party_id: party_id, kind: kind)
      scope = scope.where(user_id: user_id) if kind == "party"
      scope.exists?
    end

    def tv_connected?(party_id) = online?(party_id, "tv", nil)

    # The game master first, then the players by joining order.
    def members(party_id)
      online_ids = ChannelPresence.live.party_tabs.where(party_id: party_id).distinct.pluck(:user_id).to_set
      memberships = PartyMembership.where(party_id: party_id).includes(:user).order(role: :asc, id: :asc)
      memberships.map { |membership| member(membership, online_ids.include?(membership.user_id)) }
    end

    def member(membership, online)
      user = membership.user
      { "pseudo" => user.pseudo, "role" => membership.role, "online" => online, "dice_style" => { "color" => user.dice_color, "finish" => user.dice_finish } }
    end

    # Tells both streams who is online. A member coming or going also changes
    # what the party sees: the fog is recomputed and sent (see PartyVision).
    def broadcast(party_id, kind)
      %i[table gm].each do |audience|
        ActionCable.server.broadcast(PartyChannel.stream_name(party_id, audience), { "event" => "presence_changed" }.merge(snapshot(party_id, audience)))
      end
      PartyVision.recompute_party(party_id) if kind == "party"
    end
  end
end
