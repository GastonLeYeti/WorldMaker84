require "rails_helper"

# Acceptance, criterion 6: the single-use answer link of an e-mail broadcasts
# the updated counts and detail on its first confirmation only, and its result
# page stays generic. Contract at the top of spec/support/attendance_broadcast_helpers.rb.
RSpec.describe "Attendance broadcast: answer from an e-mail link", :attendance_broadcast, type: :request do
  include AccountsHelpers
  include AttendanceResponseHelpers

  before do
    travel_to now
    pubsub.clear
  end

  after { travel_back }

  let!(:table) { table_with_session(players: 2) }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:game_session) { table[2] }
  let(:j1_membership) { table[3][0] }
  let(:j2_membership) { table[3][1] }
  let(:j1) { j1_membership.user }
  let(:token) { issue_token(game_session, j1_membership, status_key(:present)) }

  describe "criterion 6: a valid token of J1, then the same token already consumed" do
    it "displaying the link (GET, as a mail client prefetch would) broadcasts nothing" do
      get link_path(token)

      expect(all_attendance_broadcasts).to be_empty
    end

    it "the first confirmation broadcasts the updated counts and detail to the table" do
      follow_link(token)

      expect(status_of(game_session, j1_membership)).to eq(status_key(:present))
      expect(all_attendance_broadcasts.size).to eq(1)
      [ gm, j1, j2_membership.user ].each do |member|
        messages = received_by(member, party)
        expect(messages.size).to eq(1), "#{member.pseudo} did not receive exactly one message"
        expect(messages.first["counts"]).to eq("present" => 2, "maybe" => 0, "absent" => 0, "no_response" => 1)
        expect(messages.first["members"]).to include("pseudo" => j1.pseudo, "status" => status_key(:present))
      end
    end

    it "the second confirmation of the consumed token broadcasts nothing more" do
      follow_link(token)
      first = all_attendance_broadcasts.size

      follow_link(token)

      expect(first).to eq(1)
      expect(all_attendance_broadcasts.size).to eq(1)
    end

    it "the result page names no other member and shows no e-mail address" do
      gm.update!(pseudo: "Mordrake")
      j2_membership.user.update!(pseudo: "Ysolde")
      follow_link(token)

      [ gm, j2_membership.user ].each { |other| expect(response.body).not_to include(other.pseudo) }
      [ gm, j1, j2_membership.user ].each { |user| expect(response.body).not_to include(user.email) }
    end
  end
end
