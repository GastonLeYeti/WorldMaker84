# Helpers for the acceptance specs of the live broadcast of attendance answers
# (decompte and nominative detail sent to the table when an answer is recorded).
#
# Contract asked of the developer (the ticket leaves the stream free, the specs
# need a fixed channel and message):
# - the message is broadcast by the common writing point
#   `AttendanceAnswer.record`, only once the answer is committed (nothing when
#   nothing was written: started session, refused request, rolled back
#   transaction);
# - it reaches the subscribers of a dedicated channel
#   `PlanningChannel < ApplicationCable::Channel` (parameter `party_id`),
#   game master and players of the party alike, through ONE broadcast on one
#   stream of that party that both audiences stream from (name free, ADR-05
#   naming: "party:<id>:..."). PartyChannel cannot carry it: a player streams
#   from "party:<id>:table" only (party channel acceptance specs) and the game
#   master must not stream from the table stream, which carries the table view
#   of the map. The subscription is rejected, with no stream, for an anonymous
#   connection, a TV link, a non-member, a pending invitation, a member of
#   another party and an unknown party; receive-only: no action method;
# - message, keys exactly (string or symbol keys accepted):
#     { "event" => "attendance_updated",
#       "game_session_id" => <id of the session>,
#       "counts" => { "present" => n, "maybe" => n, "absent" => n, "no_response" => n },
#       "members" => [ { "pseudo" => "...", "status" => "present" | "maybe" | "absent" | nil }, ... ] }
#   computed with the rule of the Planning read (PlanningSessionsProjection):
#   same counts, same members in the same order (game master first, present
#   by default), nil meaning "sans réponse", never "absent". No e-mail, no
#   account id, no readable identifier, nothing of another party.
#
# Classes of the feature are only referenced inside methods, so an absent
# feature makes the examples fail instead of breaking the suite load.
module AttendanceBroadcastHelpers
  EVENT = "attendance_updated".freeze
  MESSAGE_KEYS = %w[event game_session_id counts members].freeze
  COUNT_KEYS = %w[present maybe absent no_response].freeze
  MEMBER_KEYS = %w[pseudo status].freeze

  def pubsub = ActionCable.server.pubsub

  # Every message broadcast so far, by stream (test cable adapter).
  def broadcasts_by_stream = pubsub.instance_variable_get(:@channels_data) || {}

  def decode(payload)
    payload.is_a?(String) ? JSON.parse(payload) : payload.deep_stringify_keys
  end

  # Every attendance message broadcast on any stream, one per broadcast.
  def all_attendance_broadcasts
    broadcasts_by_stream.values.flatten.map { |payload| decode(payload) }.select { |message| message["event"] == EVENT }
  end

  def attendance_channel = PlanningChannel

  # Streams a subscription of +user+ to the attendance channel for +party_id+
  # listens to; empty when the subscription is rejected (anonymous when +user+
  # is nil, TV screen when +tv_link+ is given).
  def attendance_channel_streams(user, party_id, tv_link: nil)
    connection = ActionCable::Channel::ConnectionStub.new(current_user: user, tv_link: tv_link)
    channel = attendance_channel.new(connection, "attendance-broadcast-spec", { "party_id" => party_id }.with_indifferent_access)
    channel.singleton_class.include(ActionCable::Channel::ChannelStub)
    channel.subscribe_to_channel
    channel.rejected? ? [] : channel.streams.dup
  end

  # Attendance messages received on +streams+ (what a subscriber gets).
  def attendance_messages_on(streams)
    streams.flat_map { |stream| pubsub.broadcasts(stream) }.map { |payload| decode(payload) }
           .select { |message| message["event"] == EVENT }
  end

  def received_by(user, party) = attendance_messages_on(attendance_channel_streams(user, party.id))

  # Members of the Planning read reduced to the broadcast allow-list.
  def planning_members(planning_session)
    planning_session.fetch("members").map { |member| member.slice(*MEMBER_KEYS) }
  end

  def membership_of(user, party) = PartyMembership.find_by!(user: user, party: party)
end

RSpec.configure { |config| config.include AttendanceBroadcastHelpers, attendance_broadcast: true }
