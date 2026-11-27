require "rails_helper"

# The public POST of an attendance link is a mutation: it must be refused
# without a valid CSRF token (protection enabled, as in production).
RSpec.describe "Attendance link: CSRF on the public POST", type: :request do
  include AccountsHelpers
  include AttendanceResponseHelpers

  let!(:table) { table_with_session(players: 1) }
  let(:game_session) { table[2] }
  let(:member) { table[3][0] }

  before { travel_to now }
  after { travel_back }

  it "refuses the POST without a valid token and records nothing" do
    token = issue_token(game_session, member, status_key(:present))

    with_forgery_protection do
      post link_path(token)
      expect(response).to have_http_status(:unprocessable_content)
      post link_path(token), params: { authenticity_token: "forged" }
      expect(response).to have_http_status(:unprocessable_content)
    end

    expect(GameSessionAttendance.where(game_session_id: game_session.id)).to be_empty
  end

  it "accepts the POST with the CSRF token of the confirmation form" do
    token = issue_token(game_session, member, status_key(:present))

    with_forgery_protection { follow_link(token) }

    expect(status_of(game_session, member)).to eq(status_key(:present))
  end
end
