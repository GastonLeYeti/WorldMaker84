require "rails_helper"

# Acceptance, criterion 5: an answer given from the application broadcasts
# once, identically to the game master and to the player, the counts and the
# nominative detail being the ones the Planning read returns afterwards.
# Contract at the top of spec/support/attendance_broadcast_helpers.rb.
RSpec.describe "Attendance broadcast: answer from the application", :attendance_broadcast, type: :request do
  include AccountsHelpers
  include AttendanceResponseHelpers

  before do
    travel_to now
    pubsub.clear
  end

  after { travel_back }

  let!(:table) { table_with_session(players: 3) }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:game_session) { table[2] }
  let(:j1_membership) { table[3][0] }
  let(:j2_membership) { table[3][1] }
  let(:j3) { table[3][2].user }

  before do
    create(:game_session_attendance, game_session: game_session, party_membership: j1_membership, status: status_key(:present))
    create(:game_session_attendance, game_session: game_session, party_membership: j2_membership, status: status_key(:absent))
    sign_in_as(j3)
    answer(game_session, status_key(:maybe))
  end

  let(:gm_messages) { received_by(gm, party) }
  let(:j3_messages) { received_by(j3, party) }
  let(:message) { j3_messages.first }

  def planning_session_for(user)
    reset!
    sign_in_as(user)
    get "/planning/sessions", headers: { "ACCEPT" => "application/json" }
    response.parsed_body.fetch("sessions").find { |session| session["id"] == game_session.id }
  end

  describe "criterion 5: J1 present, J2 absent, J3 without answer; J3 answers « peut-être » from the application" do
    it "the answer is recorded" do
      expect(response).to be_successful
      expect(status_of(game_session, table[3][2])).to eq(status_key(:maybe))
    end

    it "a single broadcast is emitted" do
      expect(all_attendance_broadcasts.size).to eq(1)
    end

    it "the game master and J3 receive the very same message" do
      expect(gm_messages.size).to eq(1)
      expect(j3_messages).to eq(gm_messages)
    end

    it "the counts are 1 maybe, 1 absent, 0 without answer, and present = J1 plus the game master present by default " \
       "(rule of the Planning read, docs/planning-et-seances.md)" do
      expect(message&.fetch("counts")).to eq("present" => 2, "maybe" => 1, "absent" => 1, "no_response" => 0)
    end

    it "the nominative detail gives the pseudo and status of each member, game master first" do
      expected = [ [ gm, status_key(:present) ], [ j1_membership.user, status_key(:present) ],
                   [ j2_membership.user, status_key(:absent) ], [ j3, status_key(:maybe) ] ]
      expect(message&.fetch("members")).to eq(expected.map { |user, status| { "pseudo" => user.pseudo, "status" => status } })
    end

    it "the counts and the detail are identical to what the Planning read returns afterwards, for J3 and the game master" do
      expect(message).not_to be_nil
      [ j3, gm ].each do |user|
        planning = planning_session_for(user)
        expect(message["counts"]).to eq(planning.fetch("counts"))
        expect(message["members"]).to eq(planning_members(planning))
      end
    end
  end

  describe "criterion 5: « sans réponse » stays distinct from « absent » in the broadcast" do
    it "a member without answer is broadcast with a null status and counted in no_response, never in absent" do
      pubsub.clear
      GameSessionAttendance.where(party_membership_id: j1_membership.id).delete_all
      answer(game_session, status_key(:present))

      entry = message_for_latest&.fetch("members")&.find { |member| member["pseudo"] == j1_membership.user.pseudo }
      expect(entry).to eq("pseudo" => j1_membership.user.pseudo, "status" => nil)
      expect(message_for_latest.fetch("counts")).to include("no_response" => 1, "absent" => 1)
    end

    def message_for_latest = received_by(gm, party).last
  end
end
