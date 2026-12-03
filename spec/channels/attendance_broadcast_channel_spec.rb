require "rails_helper"
require "json"

# Acceptance: live broadcast of the attendance answers to the table, criteria
# 1 to 3 (reach limited to the table, receive-only channel, allow-listed
# message). Contract at the top of spec/support/attendance_broadcast_helpers.rb.
RSpec.describe "Attendance broadcast on the planning channel", :attendance_broadcast, type: :channel do
  include AttendanceResponseHelpers

  before do
    self.class.tests attendance_channel
    travel_to now
  end

  after { travel_back }

  # Table P1: game master, J1 and J2, one upcoming session.
  let!(:p1) { table_with_session(players: 2) }
  let(:party) { p1[0] }
  let(:gm) { p1[1] }
  let(:game_session) { p1[2] }
  let(:j1_membership) { p1[3][0] }
  let(:j2_membership) { p1[3][1] }
  let(:j1) { j1_membership.user }
  let(:j2) { j2_membership.user }

  # Table P2, unrelated to P1, with its own session.
  let!(:p2) { table_with_session(players: 1) }
  let(:other_party) { p2[0] }
  let(:other_gm) { p2[1] }
  let(:other_player) { p2[3][0].user }

  def tv_link_of(party)
    TvLink.create!(party: party, secret_digest: TvLink.digest_of(TvLink.generate_secret), expires_at: 12.hours.from_now)
  end

  def j2_answers(status = status_key(:maybe))
    AttendanceAnswer.record(game_session: game_session, party_membership: j2_membership, status: status)
  end

  describe "criterion 1: only the game master and the players of P1 receive the message; the member of P2, " \
           "the anonymous visitor and the account whose invitation to P1 is pending receive nothing" do
    let(:invitee) do
      create(:user).tap { |account| create(:party_invitation, party: party, creator: gm, invited_user: account) }
    end

    it "the game master, J1 and J2 of P1 each receive the attendance message" do
      j2_answers

      [ gm, j1, j2 ].each do |member|
        expect(received_by(member, party).size).to eq(1), "#{member.pseudo} did not receive exactly one message"
      end
    end

    it "the member of P2, subscribed to his own party, receives nothing" do
      j2_answers

      expect(received_by(other_player, other_party)).to be_empty
      expect(received_by(other_gm, other_party)).to be_empty
    end

    it "the member of P2 who forges the id of P1 is rejected and receives nothing" do
      expect(attendance_channel_streams(other_player, party.id)).to be_empty
      expect(attendance_channel_streams(other_gm, party.id)).to be_empty
    end

    it "an anonymous connection is rejected and receives nothing" do
      expect(attendance_channel_streams(nil, party.id)).to be_empty
    end

    it "a TV screen of P1 (link, no account) is rejected and receives nothing" do
      expect(attendance_channel_streams(nil, party.id, tv_link: tv_link_of(party))).to be_empty
    end

    it "a subscription to an unknown party is rejected, even for the game master" do
      expect(attendance_channel_streams(gm, party.id + 1_000_000)).to be_empty
    end

    it "the game master and the players of P1 are accepted" do
      [ gm, j1, j2 ].each { |member| expect(attendance_channel_streams(member, party.id)).not_to be_empty }
    end

    it "the account whose invitation to P1 is pending is rejected and receives nothing" do
      expect(attendance_channel_streams(invitee, party.id)).to be_empty
    end

    it "the message is broadcast on streams of P1 only, never on a stream of P2" do
      j2_answers

      streams = broadcasts_by_stream.select { |_stream, payloads| payloads.any? { |payload| decode(payload)["event"] == AttendanceBroadcastHelpers::EVENT } }.keys
      expect(streams).not_to be_empty
      expect(streams).to all(start_with("party:#{party.id}:"))
    end
  end

  describe "criterion 2: a member of P1 forging `perform` messages to record an answer or to broadcast " \
           "on behalf of another member gets nothing created, changed nor broadcast; no client action exists" do
    it "the attendance channel exposes no action invocable by a client" do
      expect(attendance_channel.action_methods.to_a - %w[subscribed unsubscribed]).to be_empty
    end

    it "the attendance channel defines no public instance method besides subscribed and unsubscribed" do
      expect(attendance_channel.public_instance_methods(false).map(&:to_s) - %w[subscribed unsubscribed]).to be_empty
    end

    forged = {
      "answer" => { "game_session_id" => :session, "status" => "present" },
      "record" => { "game_session_id" => :session, "status" => "present" },
      "respond" => { "game_session_id" => :session, "status" => "absent" },
      "update_attendance" => { "game_session_id" => :session, "party_membership_id" => :other, "status" => "absent" },
      "attendance_updated" => { "game_session_id" => :session, "counts" => { "present" => 9 } },
      "broadcast" => { "event" => "attendance_updated", "game_session_id" => :session, "members" => [] },
      "speak" => { "event" => "attendance_updated", "as" => :other },
      "receive" => { "event" => "attendance_updated", "game_session_id" => :session }
    }

    forged.each do |action, template|
      it "ignores a forged perform of '#{action}' by J1: no answer created or changed, nothing broadcast" do
        create(:game_session_attendance, game_session: game_session, party_membership: j2_membership,
                                         status: status_key(:present))
        data = template.transform_values { |value| { session: game_session.id, other: j2_membership.id }.fetch(value, value) }
        stub_connection current_user: j1, tv_link: nil
        subscribe(party_id: party.id)
        rows_before = attendance_rows
        broadcasts_before = broadcasts_by_stream.values.sum(&:size)

        begin
          perform(action, data)
        rescue StandardError
          nil
        end

        expect(attendance_rows).to eq(rows_before)
        expect(broadcasts_by_stream.values.sum(&:size)).to eq(broadcasts_before)
        expect(all_attendance_broadcasts).to be_empty
      end
    end
  end

  describe "criterion 3: the broadcast message carries no e-mail address and no account identifier, its keys are " \
           "exactly the allow-list (counts by status; per member: pseudo and status), and nothing of another party" do
    before do
      create(:game_session_attendance, game_session: p2[2], party_membership: p2[3][0], status: status_key(:absent))
      j2_answers
    end

    let(:message) { received_by(gm, party).first }
    let(:json) { JSON.generate(message) }
    let(:p1_users) { [ gm, j1, j2 ] }

    it "is received with exactly the keys event, game_session_id, counts and members" do
      expect(message).not_to be_nil
      expect(message.keys).to match_array(AttendanceBroadcastHelpers::MESSAGE_KEYS)
      expect(message["event"]).to eq("attendance_updated")
      expect(message["game_session_id"]).to eq(game_session.id)
    end

    it "counts carry exactly present, maybe, absent and no_response" do
      expect(message&.fetch("counts")&.keys).to match_array(AttendanceBroadcastHelpers::COUNT_KEYS)
    end

    it "each member entry carries exactly pseudo and status, one entry per member of P1" do
      members = message&.fetch("members")
      expect(members).to be_present
      expect(members).to all(satisfy { |entry| entry.keys.sort == AttendanceBroadcastHelpers::MEMBER_KEYS.sort })
      expect(members.map { |entry| entry["pseudo"] }).to match_array(p1_users.map(&:pseudo))
    end

    it "contains no e-mail address, no readable identifier and no '@' at all" do
      expect(message).not_to be_nil
      p1_users.each do |user|
        expect(json).not_to include(user.email)
        expect(json).not_to include(user.readable_id.to_s.to_json) if user.readable_id.present?
      end
      expect(json).not_to include("@")
    end

    it "contains no account id nor membership id under any key" do
      expect(message).not_to be_nil
      keys = ->(value) { value.is_a?(Hash) ? value.keys + value.values.flat_map(&keys) : Array(value).grep(Hash).flat_map(&keys) }
      expect(keys.call(message).map(&:to_s).grep(/user|account|membership|\Aid\z|email|readable/)).to be_empty
    end

    it "contains no data of P2 (members, party, session)" do
      expect(message).not_to be_nil
      [ other_gm, other_player ].each { |user| expect(json).not_to include(user.pseudo.to_json) }
      expect(json).not_to include(other_party.name.to_json) if other_party.name.present?
      expect(message["game_session_id"]).not_to eq(p2[2].id)
    end
  end
end
