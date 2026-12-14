# Receive-only channel of the TV mode of a party. A screen (identified by its
# link) and the game master (identified by the account) subscribe with the
# party id; each gets its own stream, so what is meant for the game master
# never reaches the screen. No action method: a client cannot make it
# broadcast anything.
class TvChannel < ApplicationCable::Channel
  # Screens have no account: this channel checks the link itself (see below).
  skip_callback :subscribe, :before, :require_account

  def self.screen_stream(party_id) = "tv:party:#{party_id}:screen"

  def self.game_master_stream(party_id) = "tv:party:#{party_id}:game_master"

  # Server-side timer: keeps the presence row of a screen alive.
  periodically :refresh_presence, every: PartyPresence::TOUCH_EVERY

  def subscribed
    party_id = params[:party_id].to_s
    if screen_of?(party_id)
      stream_from self.class.screen_stream(party_id)
      @presence = { party_id: party_id.to_i, kind: "tv" }
      @presence_key = PartyPresence.register(**@presence)
      transmit(TvProjection.initial_state(Party.find(party_id)))
    elsif game_master_of?(party_id)
      stream_from self.class.game_master_stream(party_id)
    else
      reject
    end
  end

  def unsubscribed
    PartyPresence.unregister(@presence_key) if @presence_key
  end

  private

  def refresh_presence
    PartyPresence.touch(@presence_key, **@presence) if @presence_key
  end

  # The link of the connection must still be usable and belong to that party.
  def screen_of?(party_id)
    link = connection.tv_link
    return false if link.nil?

    fresh = TvLink.usable.find_by(id: link.id)
    !fresh.nil? && fresh.party_id.to_s == party_id
  end

  def game_master_of?(party_id)
    user = connection.current_user
    !user.nil? && PartyMembership.gm.exists?(user_id: user.id, party_id: party_id)
  end
end
