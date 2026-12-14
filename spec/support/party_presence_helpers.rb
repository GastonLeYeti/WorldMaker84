# Helpers for the acceptance specs of the server-side presence of a party
# (decision 32: the party bar shows the players' pawns, full when connected,
# dashed when offline; the game master also sees "TV connectée").
#
# Contract asked of the developer (the specs need fixed names):
# - storage: the database, one row per open subscription, in a table behind the
#   model `ChannelPresence` (party_id, user_id nullable for a TV screen, kind "party" or "tv",
#   connection_key unique per channel instance, expires_at). A database counter
#   is shared by every server process, which a per-process memory would not be.
# - `PartyPresence` (app/services) is the one place that reads and writes it:
#   `PartyPresence::TTL` (90 seconds), `PartyPresence::TOUCH_EVERY` (30 seconds).
#   A row only counts while `expires_at` is in the future, so a phantom row left
#   by a crashed process stops counting by itself after TTL.
# - PartyChannel#subscribed registers the subscription (before the initial state
#   is transmitted, so the subscriber is online in it); #unsubscribed removes it.
#   TvChannel does the same for a screen subscription (the link is usable), never
#   for the game master stream of TvChannel and never for a rejected one.
#   Both channels refresh their own row every TOUCH_EVERY seconds with
#   `periodically` (server-side timer, no client action: the channels stay
#   receive-only).
# - `PresenceReaperJob` (also listed in config/recurring.yml, every minute)
#   deletes the expired rows and broadcasts `presence_changed` for each party
#   whose presence changed because of it.
# - a member is online while at least one unexpired PartyChannel row exists for
#   (party, user), whatever the number of tabs; a TV is connected while at least
#   one unexpired TvChannel screen row exists for the party.
# - each change of the online state of a member or of the TV broadcasts, on both
#   streams of the party, one message:
#     table: { "event" => "presence_changed", "members" => [ MEMBER, ... ] }
#     gm:    { "event" => "presence_changed", "members" => [ MEMBER, ... ], "tv_connected" => Boolean }
#     MEMBER = { "pseudo", "role" => "gm" | "player", "online", "dice_style" => { "color", "finish" } }
#   members: the game master first, then the players by joining order (accepted
#   memberships only, never a pending invitation). No other key: no e-mail, no
#   account id, never "tv_connected" on the table stream. A second tab of the
#   same member changes nothing, so broadcasts nothing.
# - the initial state of PartyChannel carries the same data under the key
#   "presence" (same shape as the event without "event"), through the audience
#   of the subscriber ("tv_connected" for the game master only).
module PartyPresenceHelpers
  MEMBER_KEYS = %w[pseudo role online dice_style].freeze

  # Game master + two players of a fresh party: [party, gm, player_a, player_b].
  def presence_table
    party = create(:party)
    gm, a, b = create_list(:user, 3)
    create(:party_membership, :game_master, party: party, user: gm)
    create(:party_membership, :player, party: party, user: a)
    create(:party_membership, :player, party: party, user: b)
    [ party, gm, a, b ]
  end

  # Opens one more tab of +user+ and returns the channel instance (one per tab).
  def open_tab(user, party)
    stub_connection current_user: user, tv_link: nil
    subscribe(party_id: party.id)
    subscription
  end

  def close_tab(tab) = tab.unsubscribe_from_channel

  # A usable TV link of +party+, and a TvChannel instance subscribed with it.
  def open_screen(party)
    # A party has at most one unrevoked link: a second screen reuses it.
    link = TvLink.find_by(party: party, revoked_at: nil) ||
           TvLink.create!(party: party, secret_digest: TvLink.digest_of(TvLink.generate_secret),
                          expires_at: 12.hours.from_now)
    with_channel(TvChannel) do
      stub_connection current_user: nil, tv_link: link
      subscribe(party_id: party.id)
      subscription
    end
  end

  # Runs the block with the channel class under test switched, then restores it.
  def with_channel(klass)
    previous = self.class.channel_class
    self.class.tests klass
    yield
  ensure
    self.class.tests previous
  end

  # Runs the server-side timers of a channel instance once (what the cable
  # server does every TOUCH_EVERY seconds while the subscription is open).
  def tick(tab)
    tab.class.periodic_timers.each do |callback, _options|
      callback.respond_to?(:call) ? tab.instance_exec(&callback) : tab.send(callback)
    end
  end

  def presence_events(party, audience)
    broadcasts(PartyChannel.stream_name(party.id, audience)).map { |raw| JSON.parse(raw) }.select { |m| m["event"] == "presence_changed" }
  end

  def member_named(message, user) = (message["members"] || message.dig("presence", "members")).find { |m| m["pseudo"] == user.pseudo }
end

RSpec.configure { |config| config.include PartyPresenceHelpers, party_presence: true }
