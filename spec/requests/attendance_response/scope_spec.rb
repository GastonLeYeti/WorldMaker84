require "rails_helper"

# Acceptance, criterion 2: a token only records the answer present / absent of
# the (session, member) couple written in it, whatever parameters are sent.
RSpec.describe "Attendance link: strictly limited scope", type: :request do
  include AccountsHelpers
  include AttendanceResponseHelpers

  let!(:table) { table_with_session(players: 2) }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:game_session) { table[2] }
  let(:member) { table[3][0] }
  let(:other_member) { table[3][1] }
  let(:other_session) { new_game_session(party: party, author: gm, starts_at: Time.utc(2026, 11, 14, 18, 0)) }

  before { travel_to now }
  after { travel_back }

  it "refuses to issue a token for the answer \"peut-être\", reserved to the application" do
    expect { issue_token(game_session, member, status_key(:maybe)) }.to raise_error { |error| expect(error).not_to be_a(NameError) }
  end

  it "records the answer of the token for its own couple" do
    follow_link(issue_token(game_session, member, status_key(:absent)))

    expect(status_of(game_session, member)).to eq(status_key(:absent))
  end

  it "ignores forged session, member and answer parameters: nothing else is written" do
    token = issue_token(game_session, member, status_key(:present))
    forged = {
      game_session_id: other_session.id, session_id: other_session.id, party_membership_id: other_member.id,
      member_id: other_member.id, status: status_key(:maybe), response: status_key(:maybe),
      attendance: { game_session_id: other_session.id, party_membership_id: other_member.id, status: status_key(:maybe) }
    }

    follow_link(token, forged)

    expect(GameSessionAttendance.where(game_session_id: other_session.id)).to be_empty
    expect(GameSessionAttendance.where(party_membership_id: other_member.id)).to be_empty
    expect(GameSessionAttendance.where(status: status_key(:maybe))).to be_empty
    expect(status_of(game_session, member)).to be_in([ nil, status_key(:present) ])
  end

  it "does not let the token of a member open a route other than the answer (no session, no party page)" do
    token = issue_token(game_session, member)

    follow_link(token)

    get "/parties/#{party.id}/partie"
    expect(response).to redirect_to("/users/sign_in")
    get "/parties/#{party.id}/game_sessions/#{game_session.id}/attendance", headers: { "ACCEPT" => "application/json" }
    expect(response.status).to be_in([ 401, 302 ])
  end

  it "does not accept the token in place of an application request" do
    token = issue_token(game_session, member)

    put attendance_path(game_session), params: { attendance: { status: status_key(:present) }, token: token },
                                       headers: { "ACCEPT" => "application/json", "Authorization" => "Bearer #{token}" }

    expect(response.status).to be_in([ 401, 302 ])
    expect(attendance_rows).to be_empty
  end
end
