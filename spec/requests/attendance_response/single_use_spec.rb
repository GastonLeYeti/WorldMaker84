require "rails_helper"

# Acceptance, criterion 3: one token records one answer; another token of the
# same couple (another mailing) keeps working although the first is consumed.
RSpec.describe "Attendance link: single use and one token per mailing", type: :request do
  include AccountsHelpers
  include AttendanceResponseHelpers

  let!(:table) { table_with_session(players: 1) }
  let(:game_session) { table[2] }
  let(:member) { table[3][0] }

  before { travel_to now }
  after { travel_back }

  it "gives a distinct token to each issue for the same couple" do
    expect(issue_token(game_session, member)).not_to eq(issue_token(game_session, member))
  end

  it "records one answer with T1, refuses its second presentation like an unknown token, then T2 still works" do
    first = issue_token(game_session, member, status_key(:present))
    second = issue_token(game_session, member, status_key(:absent))

    follow_link(first)
    expect(status_of(game_session, member)).to eq(status_key(:present))
    GameSessionAttendance.where(game_session_id: game_session.id).update_all(status: status_key(:absent))
    follow_link(first)
    replay = fingerprint(first)
    follow_link(SecureRandom.urlsafe_base64(48))
    unknown = fingerprint(first)

    expect(replay).to eq(unknown)
    expect(GameSessionAttendance.where(game_session_id: game_session.id).count).to eq(1)
    expect(status_of(game_session, member)).to eq(status_key(:absent))

    GameSessionAttendance.where(game_session_id: game_session.id).update_all(status: status_key(:present))
    follow_link(second)
    expect(status_of(game_session, member)).to eq(status_key(:absent))
    expect(GameSessionAttendance.where(game_session_id: game_session.id).count).to eq(1)
  end

  it "does not let a replayed token overwrite the answer later changed from the application" do
    token = issue_token(game_session, member, status_key(:present))
    follow_link(token)
    GameSessionAttendance.where(game_session_id: game_session.id).update_all(status: status_key(:maybe))

    follow_link(token)

    expect(status_of(game_session, member)).to eq(status_key(:maybe))
  end
end
