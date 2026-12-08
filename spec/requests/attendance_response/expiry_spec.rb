require "rails_helper"

# Acceptance, criterion 5: a token expires at the latest when the session
# starts (simulated time).
RSpec.describe "Attendance link: expiry at the start of the session", type: :request do
  include AccountsHelpers
  include AttendanceResponseHelpers

  let!(:table) { table_with_session(players: 3) }
  let(:game_session) { table[2] }
  let(:members) { table[3] }

  after { travel_back }

  it "records at D - 1 second; refuses at D and after D like any other invalid token" do
    travel_to now
    tokens = members.map { |member| issue_token(game_session, member, status_key(:present)) }

    travel_to starts_at - 1.second
    follow_link(tokens[0])
    travel_to starts_at
    follow_link(tokens[1])
    at_start = fingerprint(tokens[1])
    travel_to starts_at + 1.hour
    follow_link(tokens[2])
    after_start = fingerprint(tokens[2])
    follow_link(SecureRandom.urlsafe_base64(48))
    unknown = fingerprint(tokens[2])

    expect(status_of(game_session, members[0])).to eq(status_key(:present))
    expect(status_of(game_session, members[1])).to be_nil
    expect(status_of(game_session, members[2])).to be_nil
    expect([ at_start, after_start ]).to all(eq(unknown))
  end

  it "is not extended by a token issued long before: the limit is the start of the session, not a fixed delay" do
    travel_to starts_at - 10.days
    token = issue_token(game_session, members[0], status_key(:absent))

    travel_to starts_at + 1.second
    follow_link(token)

    expect(attendance_rows).to be_empty
  end
end
