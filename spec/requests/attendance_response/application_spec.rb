require "rails_helper"

# Acceptance, criteria 6 and 7: answering from the application is for oneself
# only, before the session, with CSRF and Pundit; "peut-être" is accepted
# there; the matrix of isolation holds on the route.
RSpec.describe "Attendance answer from the application", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include AttendanceResponseHelpers

  before { travel_to now }
  after { travel_back }

  describe "matrix of isolation on the answer route (anonyme, étranger, joueur d'une autre table, joueur, MJ)" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :put }
      let(:request_format) { :json }
      let(:allowed_roles) { :members }
      let(:answer_query) { "?attendance%5Bstatus%5D=present" }
      let(:sessions) { Hash.new { |cache, key| cache[key] = new_game_session(party: key, author: gm_user_of(key)) } }
      let(:path_for_party) { ->(party) { attendance_path(sessions[party]) + answer_query } }
      let(:other_party_resource_path) { ->(_party, other) { attendance_path(sessions[other], party) + answer_query } }
      let(:unchanged_data) { -> { attendance_rows } }

      def gm_user_of(party) = PartyMembership.find_by!(party: party, role: gm_role).user
    end
  end

  describe "matrix of isolation on the read route" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :get }
      let(:request_format) { :json }
      let(:allowed_roles) { :members }
      let(:sessions) { Hash.new { |cache, key| cache[key] = new_game_session(party: key, author: gm_user_of(key)) } }
      let(:path_for_party) { ->(party) { attendance_path(sessions[party]) } }
      let(:other_party_resource_path) { ->(_party, other) { attendance_path(sessions[other], party) } }

      def gm_user_of(party) = PartyMembership.find_by!(party: party, role: gm_role).user
    end
  end

  describe "answers of the members" do
    let!(:table) { table_with_session(players: 2) }
    let(:game_session) { table[2] }
    let(:player) { table[3][0] }
    let(:other_player) { table[3][1] }
    let(:stranger) { create(:user) }

    around { |example| with_forgery_protection { example.run } }

    it "refuses a stranger with a 404 identical to an unknown session, and records nothing" do
      sign_in_as(stranger)
      answer(game_session, status_key(:present))
      foreign = [ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]

      put "/parties/987654321/game_sessions/987654321/attendance", params: { attendance: { status: status_key(:present) } },
                                                                   headers: { "ACCEPT" => "application/json", "X-CSRF-Token" => session_csrf_token }

      expect(foreign.first).to eq(404)
      expect([ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]).to eq(foreign)
      expect(attendance_rows).to be_empty
    end

    it "records the player's own answer, \"peut-être\" included" do
      sign_in_as(player.user)

      answer(game_session, status_key(:maybe))

      expect(response).to have_http_status(:success)
      expect(status_of(game_session, player)).to eq(status_key(:maybe))
    end

    it "never answers for another player: a forged membership id leaves his answer unchanged" do
      sign_in_as(player.user)

      answer(game_session, status_key(:present),
             extra: { party_membership_id: other_player.id, game_session_id: game_session.id })
      put attendance_path(game_session), params: { party_membership_id: other_player.id, member_id: other_player.id,
                                                    attendance: { status: status_key(:absent), party_membership_id: other_player.id } },
                                         headers: { "ACCEPT" => "application/json", "X-CSRF-Token" => session_csrf_token }

      expect(GameSessionAttendance.where(party_membership_id: other_player.id)).to be_empty
      expect(GameSessionAttendance.where(party_membership_id: player.id).pluck(:status)).to all(be_in(GameSessionAttendance.statuses.keys))
    end

    it "keeps the answer of the game master apart from the players'" do
      gm_membership = PartyMembership.find_by!(party: table[0], role: gm_role)
      sign_in_as(table[1])

      answer(game_session, status_key(:absent))

      expect(status_of(game_session, gm_membership)).to eq(status_key(:absent))
      expect(GameSessionAttendance.where(party_membership_id: [ player.id, other_player.id ])).to be_empty
    end

    it "rejects the request without CSRF token and records nothing" do
      sign_in_as(player.user)

      answer(game_session, status_key(:present), token: nil)

      expect(response).not_to have_http_status(:success)
      expect(attendance_rows).to be_empty
    end

    it "rejects a status outside present / maybe / absent" do
      sign_in_as(player.user)

      answer(game_session, "perhaps")

      expect(response).not_to have_http_status(:success)
      expect(attendance_rows).to be_empty
    end

    it "returns only the own status on read, null when there is no answer" do
      sign_in_as(player.user)
      get attendance_path(game_session), headers: { "ACCEPT" => "application/json" }
      expect(response.parsed_body).to eq({ "status" => nil })

      create(:game_session_attendance, game_session: game_session, party_membership: other_player, status: status_key(:present))
      answer(game_session, status_key(:maybe))
      get attendance_path(game_session), headers: { "ACCEPT" => "application/json" }

      expect(response.parsed_body).to eq({ "status" => status_key(:maybe) })
    end
  end

  describe "session already held versus coming" do
    let!(:table) { table_with_session(players: 1) }
    let(:party) { table[0] }
    let(:gm) { table[1] }
    let(:player) { table[3][0] }
    let!(:past_session) do
      new_game_session(party: party, author: gm, starts_at: now + 1.day).tap { |held| held.update_columns(starts_at: now - 1.day) }
    end
    let!(:next_session) { new_game_session(party: party, author: gm, starts_at: now + 7.days) }

    around { |example| with_forgery_protection { example.run } }

    it "refuses the answer to the session already held and accepts the change on the coming one after a link answer" do
      follow_link(issue_token(next_session, player, status_key(:absent)))
      expect(status_of(next_session, player)).to eq(status_key(:absent))
      sign_in_as(player.user)

      answer(past_session, status_key(:present))
      expect(response).not_to have_http_status(:success)
      expect(status_of(past_session, player)).to be_nil

      answer(next_session, status_key(:maybe))
      expect(response).to have_http_status(:success)
      expect(status_of(next_session, player)).to eq(status_key(:maybe))
    end

    it "refuses the change of an existing answer once the session has started" do
      create(:game_session_attendance, game_session: past_session, party_membership: player, status: status_key(:present))
      sign_in_as(player.user)

      answer(past_session, status_key(:absent))

      expect(response).not_to have_http_status(:success)
      expect(status_of(past_session, player)).to eq(status_key(:present))
    end
  end
end
